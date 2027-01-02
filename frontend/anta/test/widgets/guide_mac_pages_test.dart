@Timeout(Duration(seconds: 250))
library;

import 'dart:async';

import 'package:anta/constants/calendar_categories.dart';
import 'package:anta/constants/guide_metrics.dart';
import 'package:anta/constants/semantics_ids.dart';
import 'package:anta/constants/shell_metrics.dart';
import 'package:anta/controllers/guide_setup_reader.dart';
import 'package:anta/l10n/app_localizations.dart';
import 'package:anta/models/calendar_guide_content.dart';
import 'package:anta/models/guide_book.dart';
import 'package:anta/models/sync_binding.dart';
import 'package:anta/pages/calendar_guide_page.dart';
import 'package:anta/pages/calendar_guide_practice_page.dart';
import 'package:anta/pages/guide_book_page.dart';
import 'package:anta/services/app_navigator.dart';
import 'package:anta/services/category_service.dart';
import 'package:anta/services/shell_controller.dart';
import 'package:anta/widgets/calendar_guide_bar.dart';
import 'package:anta/widgets/calendar_guide_grid.dart';
import 'package:anta/widgets/guide_panel.dart';
import 'package:anta/widgets/settings_panel.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:material_ui/material_ui.dart';

import '../goldens/support/golden_fonts.dart';
import '../services/pairing_support.dart';
import 'support/practice_calendar_robot.dart';
import 'support/settings_panes_harness.dart';

/// The pages of the Mac's guides that are more than read rows (§6 of
/// `docs/macos-settings-spec.md`), over the services they read: the practice
/// calendar, and the sync guide's card of her own set-up.
void main() {
  final app = SettingsPanesHarness()..register();

  setUpAll(() async {
    for (final locale in AppLocalizations.supportedLocales) {
      await initializeDateFormatting(locale.languageCode);
    }
    await loadGoldenFonts();
  });
  setUp(GuidePanelRoute.forgetLastLeft);
  tearDown(() {
    CategoryService.reset();
    CalendarCategories.updateCache(const []);
  });

  const smallest = Size(
    ShellMetrics.windowMinWidth,
    ShellMetrics.windowMinHeight,
  );
  Finder id(String identifier) => find.bySemanticsIdentifier(identifier);
  BuildContext root() => AppNavigator.navigatorKey.currentContext!;
  List<Type> pages() => [
    for (final entry
        in app.shell.routes.pushed
            .whereType<GuidePanelRoute>()
            .last
            .pages
            .stackOf(ShellColumn.detail))
      entry.page.runtimeType,
  ];

  group('the practice calendar', () {
    final page = find.byType(CalendarGuidePracticePage);
    final calendar = find
        .ancestor(
          of: find.byType(GuideCalendarBar),
          matching: find.byType(Scaffold),
        )
        .first;

    Future<PracticeCalendarRobot> practise(
      WidgetTester tester, {
      GuidePracticeLesson lesson = GuidePracticeLesson.events,
      Size surface = const Size(1280, 800),
      Locale locale = const Locale('en'),
      double textScale = 1,
    }) async {
      await app.shell.pump(
        tester,
        surface: surface,
        locale: locale,
        builder: app.builder(textScale: textScale),
      );
      unawaited(AppNavigator.toGuideHub(root()));
      await app.settle(tester);
      final row = id(SemanticsIds.calendarGuidePage(lesson.slug));
      await tester.ensureVisible(row);
      await tester.pumpAndSettle();
      await tester.tap(row);
      await app.settle(tester);
      return PracticeCalendarRobot(tester);
    }

    testWidgets('is a phone in the middle of the pane, under the pane\'s own '
        'header, and lays out by that phone\'s size', (tester) async {
      await practise(tester);
      final words = lookupAppLocalizations(const Locale('en'));
      final pane = tester.getRect(page);
      final phone = tester.getRect(calendar);
      expect(phone.width, 412);
      expect(phone.center.dx, pane.center.dx);
      expect(phone.height, 720, reason: 'the pane is lower than that');
      expect(
        MediaQuery.sizeOf(tester.element(find.byType(GuideCalendarBar))),
        phone.size,
      );

      expect(find.byTooltip(words.back), findsNothing);
      expect(
        find.descendant(
          of: find.byType(GuideCalendarBar),
          matching: find.byType(BackButton),
        ),
        findsNothing,
      );
      expect(
        find.text(GuidePracticeLesson.events.title(words)),
        findsOneWidget,
      );
      await tester.tap(id(SemanticsIds.settingsPaneBack));
      await tester.pumpAndSettle();
      expect(pages(), [CalendarGuidePage]);
      await tester.pumpWidget(const SizedBox.shrink());
    });

    testWidgets('is as high as a pane that is higher than it', (tester) async {
      await practise(tester, surface: const Size(1440, 1100));
      final pane = tester.getRect(page);
      expect(tester.getSize(calendar).height, greaterThan(720));
      expect(
        pane.bottom - tester.getRect(calendar).bottom,
        GuideMetrics.practicePictureInset,
      );
      await tester.pumpWidget(const SizedBox.shrink());
    });

    for (final locale in AppLocalizations.supportedLocales) {
      for (final textScale in [1.0, 1.25, 2.0]) {
        testWidgets('scrolls whole in the smallest window, and has room for a '
            'month of six weeks, ${locale.languageCode} $textScale', (
          tester,
        ) async {
          await practise(
            tester,
            surface: smallest,
            locale: locale,
            textScale: textScale,
          );
          expect(
            tester.getSize(calendar),
            Size(412, textScale == 1 ? 720 : 915),
          );
          final pane = tester.getRect(page);
          expect(tester.getRect(calendar).bottom, greaterThan(pane.bottom));
          final scroll = Scrollable.of(tester.element(calendar)).position;
          scroll.jumpTo(scroll.maxScrollExtent);
          await tester.pump();
          expect(
            tester.getRect(calendar).bottom,
            pane.bottom - GuideMetrics.practicePictureInset,
          );

          // One of any twelve months in a row has six.
          final next = find
              .descendant(
                of: find.byType(GuideCalendarGrid),
                matching: find.byIcon(Icons.chevron_right_rounded),
              )
              .first;
          for (var month = 0; month < 12; month++) {
            await tester.ensureVisible(next);
            await tester.tap(next);
            await tester.pumpAndSettle();
            expect(tester.takeException(), isNull, reason: 'month $month');
          }
          await tester.pumpWidget(const SizedBox.shrink());
        });
      }
    }

    testWidgets('its sheets open and close over the panel', (tester) async {
      final robot = await practise(tester);
      await robot.openFilters();
      expect(id(SemanticsIds.panel), findsOneWidget);
      await robot.tapId(SemanticsIds.filterHolidays);
      await robot.tapId(SemanticsIds.filterApply);
      expect(id(SemanticsIds.panel), findsNothing);
      expect(robot.filterBadge, 1);
      expect(pages(), [CalendarGuidePage, CalendarGuidePracticePage]);
      await tester.pumpWidget(const SizedBox.shrink());
    });
  });

  testWidgets('the sync guide\'s set-up card says what was done in the '
      'Settings that lay over it, once they close', (tester) async {
    final sources = GuideSetupReader.sources;
    addTearDown(() => GuideSetupReader.sources = sources);
    final auth = FakeAuthService(user: userA);
    addTearDown(auth.dispose);
    SyncBinding? binding;
    GuideSetupReader.sources = () => GuideSetupSources(
      auth: auth,
      storedPairing: () => throw StateError('memory answers the pair'),
      binding: () async => binding,
      share: () => throw StateError('never paired'),
      pairedInMemory: () => false,
      knownSharing: () => null,
      pairingWrites: () => const Stream.empty(),
    );
    await app.shell.pump(tester, builder: app.builder());
    unawaited(AppNavigator.toGuideBook(root(), GuideBook.sync));
    await app.settle(tester);
    final guide = tester.state(find.byType(GuideBookPage));
    Finder done() => find.descendant(
      of: id(SemanticsIds.guideSyncSetupRow('sync')),
      matching: find.byIcon(Icons.check_circle_rounded),
    );
    expect(done(), findsNothing);

    await app.openOver(tester);
    final over = app.shell.routes.pushed.whereType<SettingsPanelRoute>().last;
    expect(over.isCurrent, isTrue);
    binding = SyncBinding(
      spaceId: 'space',
      ownerUid: userA.uid,
      accountUid: userA.uid,
    );
    over.close();
    await app.settle(tester);
    await tester.pumpAndSettle();

    expect(pages(), [GuideBookPage]);
    expect(tester.state(find.byType(GuideBookPage)), same(guide));
    expect(done(), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
  });
}
