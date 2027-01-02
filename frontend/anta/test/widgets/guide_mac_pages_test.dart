@Timeout(Duration(seconds: 250))
library;

import 'dart:async';

import 'package:anta/bloc/pairing/pairing_bloc.dart';
import 'package:anta/bloc/share/share_bloc.dart';
import 'package:anta/bloc/sync/sync_bloc.dart';
import 'package:anta/constants/calendar_categories.dart';
import 'package:anta/constants/guide_metrics.dart';
import 'package:anta/constants/semantics_ids.dart';
import 'package:anta/constants/shell_metrics.dart';
import 'package:anta/controllers/guide_setup_reader.dart';
import 'package:anta/l10n/app_localizations.dart';
import 'package:anta/models/calendar_guide_content.dart';
import 'package:anta/models/guide_book.dart';
import 'package:anta/models/nav_destination.dart';
import 'package:anta/models/sync_binding.dart';
import 'package:anta/pages/calendar_guide_page.dart';
import 'package:anta/pages/calendar_guide_practice_page.dart';
import 'package:anta/pages/guide_book_page.dart';
import 'package:anta/services/app_navigator.dart';
import 'package:anta/services/category_service.dart';
import 'package:anta/services/share_service.dart';
import 'package:anta/services/shell_controller.dart';
import 'package:anta/widgets/calendar_guide_bar.dart';
import 'package:anta/widgets/calendar_guide_grid.dart';
import 'package:anta/widgets/day_summary_panel.dart';
import 'package:anta/widgets/guide_panel.dart';
import 'package:anta/widgets/settings_panel.dart';
import 'package:anta/widgets/split_panel.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get_it/get_it.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:material_ui/material_ui.dart';

import '../goldens/support/golden_fonts.dart';
import '../services/pairing_support.dart';
import '../support/fake_share_service.dart';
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
    await loadMacFontStandIn();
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
      expect(phone.height, 640, reason: 'the pane is lower than that');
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
      expect(tester.getSize(calendar).height, greaterThan(640));
      expect(
        pane.bottom - tester.getRect(calendar).bottom,
        GuideMetrics.practicePictureInset,
      );
      await tester.pumpWidget(const SizedBox.shrink());
    });

    for (final locale in AppLocalizations.supportedLocales) {
      testWidgets(
        'has the tour\'s line and the "+" it asks for both in view in '
        'a window of the usual size, ${locale.languageCode}',
        (tester) async {
          final robot = await practise(tester, locale: locale);
          final pane = tester.getRect(page);
          final header = tester.getRect(find.byType(PaneHeader));
          final line = tester.getRect(robot.lineSlot);
          expect(line.top, greaterThanOrEqualTo(header.bottom));
          expect(line.bottom, lessThan(pane.bottom));
          final add = id(SemanticsIds.practiceAddEvent);
          expect(tester.getCenter(add).dy, lessThan(pane.bottom));
          expect(add.hitTestable(), findsOneWidget);
          await tester.pumpWidget(const SizedBox.shrink());
        },
      );
    }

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
          final size = tester.getSize(calendar);
          expect(size.width, 412);
          expect(size.height, switch (textScale) {
            1 => 640,
            2 => 726,
            _ => allOf(greaterThan(640), lessThan(726)),
          });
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
            final day = find.byType(DaySummaryPanel);
            expect(
              tester
                  .getRect(
                    find.descendant(of: day, matching: find.byType(Text)).first,
                  )
                  .bottom,
              lessThanOrEqualTo(tester.getRect(day).bottom),
              reason: 'the picked day is named, month $month',
            );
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

  group('the way back gives way to the title', () {
    RenderParagraph lineOf(WidgetTester tester, String text) =>
        tester.renderObject<RenderParagraph>(
          find.descendant(
            of: find.descendant(
              of: find.byType(PaneHeader),
              matching: find.text(text),
            ),
            matching: find.byType(RichText),
          ),
        );
    // `find.byTooltip` finds none that is left out of the semantics.
    Finder tooltip(String text) => find.byWidgetPredicate(
      (widget) => widget is Tooltip && widget.message == text,
    );
    Finder label(String text) => find.descendant(
      of: id(SemanticsIds.settingsPaneBack),
      matching: find.text(text),
    );

    Future<(String, String)> open(
      WidgetTester tester, {
      Size surface = const Size(1280, 800),
      Locale locale = const Locale('de'),
      double textScale = 1,
    }) async {
      await app.shell.pump(
        tester,
        surface: surface,
        locale: locale,
        builder: app.builder(textScale: textScale),
      );
      unawaited(
        AppNavigator.toCalendarGuideTopic(root(), CalendarGuideTopic.events),
      );
      await app.settle(tester);
      final words = lookupAppLocalizations(locale);
      return (
        CalendarGuideTopic.events.title(words),
        GuideBook.calendar.title(words),
      );
    }

    testWidgets('to its chevron where both do not fit, which still says the '
        'words, and a title cut after that is whole in its tooltip', (
      tester,
    ) async {
      final (title, back) = await open(tester, surface: smallest);
      expect(label(back), findsNothing);
      expect(
        find.descendant(
          of: id(SemanticsIds.settingsPaneBack),
          matching: find.byIcon(Icons.chevron_left_rounded),
        ),
        findsOneWidget,
      );
      expect(tooltip(back), findsOneWidget);
      expect(
        tester
            .getSemantics(id(SemanticsIds.settingsPaneBack))
            .getSemanticsData()
            .value,
        back,
      );

      final line = lineOf(tester, title);
      expect(line.size.width, greaterThan(300), reason: 'it had about 240');
      expect(
        tooltip(title),
        line.didExceedMaxLines ? findsOneWidget : findsNothing,
      );
      expect(find.semantics.byLabel(title), findsOne);
      await tester.pumpWidget(const SizedBox.shrink());
    });

    testWidgets('at twice the text too, where a title is cut all the same and '
        'its tooltip has the rest', (tester) async {
      final (title, back) = await open(tester, surface: smallest, textScale: 2);
      expect(label(back), findsNothing);
      expect(lineOf(tester, title).didExceedMaxLines, isTrue);
      expect(tooltip(title), findsOneWidget);
      expect(find.semantics.byLabel(title), findsOne);
      await tester.pumpWidget(const SizedBox.shrink());
    });

    testWidgets('but has its whole words where that one leaves the room', (
      tester,
    ) async {
      final (title, back) = await open(tester, locale: const Locale('en'));
      expect(lineOf(tester, title).didExceedMaxLines, isFalse);
      expect(lineOf(tester, back).didExceedMaxLines, isFalse);
      expect(tooltip(title), findsNothing);
      await tester.pumpWidget(const SizedBox.shrink());
    });

    testWidgets('and never has less than it had beside a whole title', (
      tester,
    ) async {
      final (title, back) = await open(tester);
      expect(lineOf(tester, title).didExceedMaxLines, isFalse);
      expect(
        lineOf(tester, back).size.width,
        greaterThanOrEqualTo(ShellMetrics.backLabelMaxWidth),
      );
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
    // What the page that the row opens asks for.
    final gateway = FakePairingGateway();
    addTearDown(gateway.dispose);
    GetIt.I
      ..registerFactory<SyncBloc>(() => SyncBloc(authService: auth))
      ..registerFactory<ShareBloc>(
        () => ShareBloc(
          service: () async =>
              FakeShareService(availability: const ShareNotPaired()),
          calendarChanges: const Stream.empty(),
        ),
      )
      ..registerFactory<PairingBloc>(
        () => PairingBloc(authService: auth, gateway: gateway),
      );
    addTearDown(GetIt.I.reset);
    await app.shell.pump(tester, builder: app.builder());
    unawaited(AppNavigator.toGuideBook(root(), GuideBook.sync));
    await app.settle(tester);
    final guide = tester.state(find.byType(GuideBookPage));
    Finder done() => find.descendant(
      of: id(SemanticsIds.guideSyncSetupRow('sync')),
      matching: find.byIcon(Icons.check_circle_rounded),
    );
    expect(done(), findsNothing);

    await tester.ensureVisible(id(SemanticsIds.guideSyncSetupRow('sync')));
    await tester.tap(id(SemanticsIds.guideSyncSetupRow('sync')));
    await app.settle(tester);
    final over = app.shell.routes.pushed.whereType<SettingsPanelRoute>().last;
    expect(over.isCurrent, isTrue);
    expect(over.pages.section?.kind, NavDestinationKind.syncSettings);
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
