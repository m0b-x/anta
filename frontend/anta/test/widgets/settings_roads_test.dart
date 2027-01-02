import 'dart:async';

import 'package:anta/constants/semantics_ids.dart';
import 'package:anta/constants/shell_metrics.dart';
import 'package:anta/models/calendar_event.dart';
import 'package:anta/models/folder.dart';
import 'package:anta/models/nav_destination.dart';
import 'package:anta/models/partner_look.dart';
import 'package:anta/pages/calendar_guide_page.dart';
import 'package:anta/services/app_commands.dart';
import 'package:anta/services/app_navigator.dart';
import 'package:anta/services/folder_storage_service.dart';
import 'package:anta/services/mac_window.dart';
import 'package:anta/services/quick_alarm_request.dart';
import 'package:anta/services/shell_controller.dart';
import 'package:anta/services/text_zoom.dart';
import 'package:anta/services/unsaved_work_registry.dart';
import 'package:anta/widgets/app_wide_commands.dart';
import 'package:anta/widgets/guide_panel.dart';
import 'package:anta/widgets/settings_panel.dart';
import 'package:anta/widgets/shared_event_sheet.dart';
import 'package:anta/widgets/split_panel.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get_it/get_it.dart';
import 'package:material_ui/material_ui.dart';

import 'support/holding_page.dart';
import 'support/shell_harness.dart';

const _editor = NavDestination(NavDestinationKind.markdownSettings);
const _calendarSettings = NavDestination(NavDestinationKind.calendarSettings);
final _topFolder = NavDestination.folder(folderId: 'top', title: 'Top');
final _deepFolder = NavDestination.folder(folderId: 'deep', title: 'Deep');
final _folderInDeep = NavDestination.folder(folderId: 'in', title: 'In');
final _day = DateTime.utc(2027, 1, 4);

/// The sidebar's two levels, and a folder below them.
class _Folders extends Fake implements FolderStorageService {
  @override
  Future<List<Folder>> getAncestors(
    String folderId, {
    bool stopAtDeleted = false,
  }) async => [
    if (folderId == 'deep')
      for (final id in const ['above', 'top'])
        Folder(id: id, name: id, createdAt: DateTime.utc(2027)),
  ];
}

/// The roads from elsewhere while the Mac's Settings are open (G17 and G23 of
/// `docs/macos-settings.md`), over stub pages: each with a clean pane, with one
/// that holds something and says no, then yes, with one in the middle of a step
/// and with a sheet of the pane's open. A road that cannot go and asks nothing
/// sounds the system's alert (G34). The real word list and the real Sync page
/// have theirs in `settings_panel_test.dart`, the real Calendar and Checks page
/// in `settings_roads_pages_test.dart`.
void main() {
  late ShellHarness shell;
  late Held held;
  late List<String> searched;
  late int published;

  /// How often the system's alert sounded.
  late int alerts;

  setUp(() {
    published = 0;
    alerts = 0;
    TestWidgetsFlutterBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, (call) async {
          if (call.method == 'SystemSound.play' &&
              call.arguments == 'SystemSoundType.alert') {
            alerts++;
          }
          return null;
        });
    SettingsPanelRoute.forgetLastLeft();
    GuidePanelRoute.forgetLastLeft();
    shell = ShellHarness();
    held = Held();
    searched = [];
    GetIt.I
      ..registerSingleton<FolderStorageService>(_Folders())
      ..registerSingleton(UnsavedWorkRegistry());
  });

  tearDown(() async {
    TestWidgetsFlutterBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, null);
    AppNavigator.pendingCalendarOccurrence.value = null;
    AppNavigator.pendingOverviewLook.value = null;
    AppNavigator.pendingReportLook.value = null;
    AppNavigator.sharingRequested.value = false;
    QuickAlarmRequest.instance.take();
    await GetIt.I.reset();
  });

  SettingsPanelRoute panel() =>
      shell.routes.pushed.whereType<SettingsPanelRoute>().single;
  GuidePanelRoute guides() =>
      shell.routes.pushed.whereType<GuidePanelRoute>().last;
  BuildContext at(WidgetTester tester, String page) =>
      tester.element(find.text('page $page'));
  List<String?> listed(ShellColumn column) => [
    for (final entry in shell.controller.stackOf(column))
      entry.destination?.kind.name,
  ];

  /// Settings over the section [beneath], its pane holding [held], or in the
  /// middle of a step that it has to see the end of.
  Future<void> openSettings(
    WidgetTester tester, {
    List<NavDestination> beneath = const [allNotesPlace],
    bool isInStep = false,
  }) async {
    await shell.pump(tester);
    for (final place in beneath) {
      unawaited(
        AppNavigator.rootPush<void>(
          StubPage(place.noteId ?? place.folderId ?? place.kind.name),
          destination: place,
          from: identical(place, beneath.first) ? null : ShellColumn.list,
        ),
      );
    }
    shell.controller.onSearchAsked = (query, {required takesKeys}) =>
        searched.add('$query $takesKeys');
    unawaited(
      shell.open(
        _editor,
        page: isInStep
            ? const PaneHold(isHeld: true, child: StubPage('of settings'))
            : HoldingPage(held),
      ),
    );
    await tester.pumpAndSettle();
    shell.routes.pushed.removeWhere((route) => route is! SettingsPanelRoute);
  }

  Future<void> openSheet(WidgetTester tester, String on) async {
    unawaited(
      showDialog<void>(
        context: at(tester, on),
        builder: (_) => const AlertDialog(content: Text('typed in a sheet')),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> openOver(
    WidgetTester tester, {
    NavDestination place = overWindowPlace,
  }) async {
    unawaited(shell.open(place, page: const StubPage('over')));
    await tester.pumpAndSettle();
  }

  Future<void> answer(WidgetTester tester, {required bool mayGo}) async {
    held.mayGo = mayGo;
    await tester.tap(find.text('answer'));
    await tester.pumpAndSettle();
  }

  /// A road that starts on a page over the panel, and what it ends in.
  final fromPages =
      <
        String,
        ({
          List<NavDestination> beneath,
          Future<void> Function(BuildContext over) go,
          bool Function() isThere,
        })
      >{
        'Open folder, one in its column': (
          beneath: [_topFolder, _deepFolder, _folderInDeep],
          go: (over) =>
              AppNavigator.popToFolder(over, folderId: 'deep', title: 'Deep'),
          isThere: () =>
              shell.controller.stackOf(ShellColumn.list).last.destination ==
              _deepFolder,
        ),
        'Open folder, a section': (
          beneath: [_topFolder, _deepFolder],
          go: (over) =>
              AppNavigator.popToFolder(over, folderId: 'top', title: 'Top'),
          isThere: () =>
              shell.controller.stackOf(ShellColumn.list).last.destination ==
              _topFolder,
        ),
        'the menu of ancestors, Root': (
          beneath: const [allNotesPlace],
          go: AppNavigator.popToAncestor,
          isThere: () => shell.controller.section == null,
        ),
        'back to the first page': (
          beneath: const [allNotesPlace],
          go: (over) async => AppNavigator.popUntilFirst(over),
          isThere: () => shell.controller.section == null,
        ),
        'a tapped tag': (
          beneath: const [allNotesPlace],
          go: (over) => AppNavigator.toSearch(over, query: '#gym'),
          isThere: () => searched.join() == '#gym true',
        ),
        'an occurrence from a list, on the calendar beneath': (
          beneath: const [calendarPlace],
          go: (_) => AppNavigator.toCalendarOccurrenceFromList(
            day: _day,
            eventId: 'e1',
          ),
          isThere: () =>
              AppNavigator.pendingCalendarOccurrence.value ==
              (day: _day, eventId: 'e1'),
        ),
      };

  group('a road from a page over Settings', () {
    for (final MapEntry(key: name, value: road) in fromPages.entries) {
      testWidgets('$name: with a clean pane it goes at once', (tester) async {
        await openSettings(tester, beneath: road.beneath);
        await openOver(tester);

        unawaited(road.go(at(tester, 'over')));
        await tester.pumpAndSettle();
        expect(road.isThere(), isTrue);
        expect(held.asked, 0);
        expect(panel().isActive, isFalse);
        expect(shell.controller.isInFront, isTrue);
        expect(find.text('page over', skipOffstage: false), findsNothing);
      });

      testWidgets('$name: it asks the pane once, a no keeps every page and '
          'drops it, a yes lets it go', (tester) async {
        await openSettings(tester, beneath: road.beneath);
        await openOver(tester);
        held.isDirty = true;
        final section = shell.controller.section;

        var isOver = false;
        unawaited(
          road.go(at(tester, 'over')).whenComplete(() => isOver = true),
        );
        await tester.pumpAndSettle();
        expect(held.asked, 1);
        expect(find.text('page over'), findsOneWidget, reason: 'beneath it');
        expect(road.isThere(), isFalse);
        await answer(tester, mayGo: false);
        expect(held.asked, 1);
        expect(isOver, isTrue, reason: 'the page shuts its doors until then');
        expect(road.isThere(), isFalse);
        expect(shell.controller.section, section);
        expect(panel().isActive, isTrue);
        expect(panel().pages.section, _editor);
        expect(find.text('page over').hitTestable(), findsOneWidget);

        unawaited(road.go(at(tester, 'over')));
        await tester.pumpAndSettle();
        await answer(tester, mayGo: true);
        expect(held.asked, 2);
        expect(road.isThere(), isTrue);
        expect(panel().isActive, isFalse);
        expect(shell.controller.isInFront, isTrue);
        expect(alerts, 0, reason: 'the question says it');
      });

      testWidgets('$name: a pane in the middle of a step keeps every page, '
          'and the alert sounds', (tester) async {
        await openSettings(tester, beneath: road.beneath, isInStep: true);
        await openOver(tester);
        unawaited(road.go(at(tester, 'over')));
        await tester.pumpAndSettle();
        expect(alerts, 1);
        expect(road.isThere(), isFalse);
        expect(find.text('page over').hitTestable(), findsOneWidget);
        expect(panel().isActive, isTrue);
      });
    }

    for (final name in fromPages.keys.where((name) => !name.startsWith('an'))) {
      testWidgets('$name: a sheet of the pane under that page keeps it all, '
          'and the alert sounds', (tester) async {
        final road = fromPages[name]!;
        await openSettings(tester, beneath: road.beneath);
        await openSheet(tester, 'of settings');
        await openOver(tester);

        var isOver = false;
        unawaited(
          road.go(at(tester, 'over')).whenComplete(() => isOver = true),
        );
        await tester.pumpAndSettle();
        expect(isOver, isTrue);
        expect(alerts, 1);
        expect(road.isThere(), isFalse);
        expect(find.text('page over'), findsOneWidget);
        expect(panel().isActive, isTrue);
        shell.navigator.pop();
        await tester.pumpAndSettle();
        expect(find.text('typed in a sheet'), findsOneWidget);
      });
    }

    testWidgets('Open folder, one that is a route beneath the panel', (
      tester,
    ) async {
      await shell.pump(tester);
      unawaited(
        shell.navigator.push(
          MaterialPageRoute<void>(
            settings: RouteSettings(arguments: _topFolder),
            builder: (_) => const StubPage('folder'),
          ),
        ),
      );
      await tester.pumpAndSettle();
      unawaited(shell.open(_editor, page: HoldingPage(held)));
      await tester.pumpAndSettle();
      await openOver(tester);
      held.isDirty = true;
      Future<void> go(bool mayGo) async {
        unawaited(
          AppNavigator.popToFolder(
            at(tester, 'over'),
            folderId: 'top',
            title: 'Top',
          ),
        );
        await tester.pumpAndSettle();
        await answer(tester, mayGo: mayGo);
      }

      await go(false);
      expect(find.text('page over'), findsOneWidget);
      expect(panel().isActive, isTrue);
      await go(true);
      expect(find.text('page folder'), findsOneWidget);
      expect(panel().isActive, isFalse);
    });

    testWidgets('a form beneath the panel stays, over the page that it '
        'belongs to', (tester) async {
      await shell.pump(tester);
      unawaited(shell.open(allNotesPlace));
      await tester.pumpAndSettle();
      await openSheet(tester, 'allNotes');
      unawaited(shell.open(_editor, page: HoldingPage(held)));
      await tester.pumpAndSettle();
      await openOver(tester);

      unawaited(AppNavigator.popToAncestor(at(tester, 'over')));
      await tester.pumpAndSettle();
      expect(panel().isActive, isFalse);
      expect(find.text('typed in a sheet'), findsOneWidget);
      expect(shell.controller.section, allNotesPlace);
    });

    testWidgets('an occurrence from a list: the list stays over its page '
        'until the pane has said yes', (tester) async {
      await openSettings(tester, beneath: const [calendarPlace]);
      await openOver(tester);
      await openSheet(tester, 'over');
      held.isDirty = true;
      Future<void> go() async {
        unawaited(
          AppNavigator.toCalendarOccurrenceFromList(day: _day, eventId: 'e1'),
        );
        await tester.pumpAndSettle();
      }

      await go();
      await answer(tester, mayGo: false);
      expect(find.text('typed in a sheet'), findsOneWidget);
      expect(AppNavigator.pendingCalendarOccurrence.value, isNull);

      await go();
      await answer(tester, mayGo: true);
      expect(find.text('typed in a sheet'), findsNothing);
      expect(find.text('page calendar'), findsOneWidget);
      expect(AppNavigator.pendingCalendarOccurrence.value, (
        day: _day,
        eventId: 'e1',
      ));
      expect(
        shell.routes.pushed.whereType<PageRoute<dynamic>>(),
        hasLength(2),
        reason: 'the panel and the page over it, and no second calendar',
      );
    });

    testWidgets('an occurrence from a list, with no calendar there: the one '
        'that opens is the section', (tester) async {
      await openSettings(tester);
      await openOver(tester);
      unawaited(
        AppNavigator.toCalendarOccurrenceFromList(day: _day, eventId: 'e1'),
      );
      // No frame after it: that page is the app's own.
      expect(panel().isActive, isFalse);
      expect(shell.controller.section, calendarPlace);
      await tester.pumpWidget(const SizedBox.shrink());
    });

    testWidgets('an occurrence from a list: with a form of the pane under the '
        'page the calendar opens over it, and the form stays', (tester) async {
      await openSettings(tester, beneath: const [calendarPlace]);
      await openSheet(tester, 'of settings');
      await openOver(tester);
      await openSheet(tester, 'over');
      unawaited(
        AppNavigator.toCalendarOccurrenceFromList(day: _day, eventId: 'e1'),
      );
      // No frame after it: that page is the app's own.
      expect(
        shell.routes.pushed.last.settings.name,
        AppNavigator.occurrenceCalendarRouteName,
      );
      expect(panel().isActive, isTrue);
      expect(AppNavigator.pendingCalendarOccurrence.value, isNull);
      await tester.pumpWidget(const SizedBox.shrink());
    });
  });

  /// What the platform asks for, each with its page beneath the panel; and
  /// whether it opens one over a sheet, or leaves it to the page beneath.
  final note = NavDestination.note(noteId: 'n1', folderId: 'f1');
  final fromPlatform =
      <
        String,
        (
          NavDestination,
          Future<void> Function(),
          bool Function() isServed,
          bool opensOver,
        )
      >{
        'an event': (
          calendarPlace,
          () => AppNavigator.toCalendarOccurrence(day: _day, eventId: 'e1'),
          () => AppNavigator.pendingCalendarOccurrence.value != null,
          true,
        ),
        'the quick alarm': (
          calendarPlace,
          AppNavigator.toCalendarQuickAlarm,
          () => QuickAlarmRequest.instance.hasPending,
          false,
        ),
        'the alerts': (
          const NavDestination(NavDestinationKind.alerts),
          AppNavigator.toAlertsFromPlatform,
          () => shell.controller.isInFront,
          true,
        ),
        'a check': (
          const NavDestination(NavDestinationKind.calendarChecks),
          () => AppNavigator.toCalendarChecksFromPlatform(
            publish: () => published++,
          ),
          () => published > 0,
          false,
        ),
        'a digest of the Overview': (
          const NavDestination(NavDestinationKind.calendarOverview),
          () => AppNavigator.toCalendarOverviewLook(
            start: _day,
            end: _day,
            categoryIds: const {},
          ),
          () => AppNavigator.pendingOverviewLook.value != null,
          true,
        ),
        'a digest of the Report': (
          const NavDestination(NavDestinationKind.calendarReport),
          () => AppNavigator.toCalendarReportLook(
            start: _day,
            end: _day,
            categoryIds: const {},
          ),
          () => AppNavigator.pendingReportLook.value != null,
          true,
        ),
        'Open note': (
          note,
          () => AppNavigator.toNoteFromPlatform(folderId: 'f1', noteId: 'n1'),
          () => shell.controller.isInFront,
          false,
        ),
      };

  group('the platform\'s tap while Settings are open', () {
    for (final MapEntry(key: name, value: (place, go, isServed, opensOver))
        in fromPlatform.entries) {
      for (final (over, where) in const [
        (null, ''),
        (overWindowPlace, ', from under a page over the panel'),
        (
          NavDestination(NavDestinationKind.calendarGuide),
          ', from under the guides over the panel',
        ),
      ]) {
        final isCovered = over != null;
        testWidgets('$name$where: with a clean pane its page is served at '
            'once', (tester) async {
          await openSettings(tester, beneath: [place]);
          if (over != null) await openOver(tester, place: over);
          final pushed = shell.routes.pushed.length;

          unawaited(go());
          await tester.pumpAndSettle();
          expect(panel().isActive, isFalse);
          expect(isServed(), isTrue);
          expect(shell.controller.isInFront, isTrue);
          expect(find.text('page over', skipOffstage: false), findsNothing);
          expect(shell.routes.pushed, hasLength(pushed), reason: 'no second');
        });

        testWidgets('$name$where: a no keeps the panel and serves nothing, a '
            'yes lets go', (tester) async {
          await openSettings(tester, beneath: [place]);
          if (over != null) await openOver(tester, place: over);
          held.isDirty = true;
          final top = isCovered ? 'page over' : 'page of settings';

          unawaited(go());
          await tester.pumpAndSettle();
          expect(held.asked, 1);
          expect(isServed(), isFalse);
          // A second one takes the first's place, and not the question's.
          unawaited(go());
          await tester.pumpAndSettle();
          expect(isServed(), isFalse);
          await answer(tester, mayGo: false);
          expect(held.asked, 1);
          expect(panel().isActive, isTrue);
          expect(find.text(top).hitTestable(), findsOneWidget);
          expect(isServed(), isFalse);

          unawaited(go());
          await tester.pumpAndSettle();
          await answer(tester, mayGo: true);
          expect(held.asked, 2);
          expect(panel().isActive, isFalse);
          expect(isServed(), isTrue);
          expect(alerts, 0);
        });

        testWidgets('$name$where: a pane in the middle of a step keeps '
            'everything and serves nothing, and the alert sounds', (
          tester,
        ) async {
          await openSettings(tester, beneath: [place], isInStep: true);
          if (over != null) await openOver(tester, place: over);
          final pushed = shell.routes.pushed.length;
          unawaited(go());
          await tester.pumpAndSettle();
          expect(alerts, 1);
          expect(isServed(), isFalse);
          expect(panel().isActive, isTrue);
          expect(shell.routes.pushed, hasLength(pushed));
          expect(
            find
                .text(isCovered ? 'page over' : 'page of settings')
                .hitTestable(),
            findsOneWidget,
          );
        });
      }

      testWidgets(
        '$name: a sheet over the panel stays, ${opensOver ? 'and '
                  'its page opens over that' : 'and no page opens'}',
        (tester) async {
          await openSettings(tester, beneath: [place]);
          held.isDirty = true;
          await openSheet(tester, 'of settings');
          final pushed = shell.routes.pushed.length;

          unawaited(go());
          // No frame after a push: that page is the app's own.
          if (!opensOver) await tester.pumpAndSettle();
          expect(held.asked, 0);
          expect(find.text('typed in a sheet'), findsOneWidget);
          expect(panel().isActive, isTrue);
          expect(alerts, name == 'Open note' ? 1 : 0);
          expect(shell.routes.pushed, hasLength(pushed + (opensOver ? 1 : 0)));
          await tester.pumpWidget(const SizedBox.shrink());
        },
      );
    }

    testWidgets('a page that is not beneath takes its place beside the '
        'sidebar, the panel gone', (tester) async {
      await openSettings(tester);
      unawaited(AppNavigator.toAlertsFromPlatform());
      // No frame after it: that page is the app's own.
      expect(panel().isActive, isFalse);
      expect(shell.controller.section?.kind, NavDestinationKind.alerts);
      await tester.pumpWidget(const SizedBox.shrink());
    });

    testWidgets('Open note, with the note on a route of its own under a page '
        'that may not go: that stays, and the alert sounds', (tester) async {
      await shell.pump(tester);
      await openOver(tester);
      for (final (page, place) in [
        (const StubPage('note'), note),
        (const PopScope(canPop: false, child: StubPage('kept')), null),
      ]) {
        unawaited(AppNavigator.rootPush<void>(page, destination: place));
        await tester.pumpAndSettle();
      }
      unawaited(AppNavigator.toNoteFromPlatform(folderId: 'f1', noteId: 'n1'));
      await tester.pumpAndSettle();
      expect(alerts, 1);
      expect(find.text('page kept').hitTestable(), findsOneWidget);
    });

    testWidgets('the newest counts: one that comes while the pane is asked '
        'takes the place of the way out', (tester) async {
      await openSettings(tester, beneath: const [calendarPlace]);
      held.isDirty = true;
      panel().close();
      await tester.pumpAndSettle();
      unawaited(AppNavigator.toCalendarOccurrence(day: _day, eventId: 'e1'));
      unawaited(AppNavigator.toCalendarOccurrence(day: _day, eventId: 'e2'));
      await tester.pumpAndSettle();
      expect(held.asked, 1);
      expect(AppNavigator.pendingCalendarOccurrence.value, isNull);
      await answer(tester, mayGo: true);
      expect(AppNavigator.pendingCalendarOccurrence.value?.eventId, 'e2');
      expect(panel().isActive, isFalse);
    });
  });

  group('a guide over Settings', () {
    Future<void> openGuide(WidgetTester tester, {bool atTopic = false}) async {
      unawaited(
        AppNavigator.push<void>(
          at(tester, 'of settings'),
          const StubPage('guide'),
          destination: const NavDestination(NavDestinationKind.calendarGuide),
        ),
      );
      await tester.pumpAndSettle();
      if (!atTopic) return;
      unawaited(
        AppNavigator.push<void>(
          at(tester, 'guide'),
          const StubPage('topic'),
          kind: UnstampedPage.guideTopic,
        ),
      );
      await tester.pumpAndSettle();
    }

    void ask(WidgetTester tester, String from) => unawaited(
      AppNavigator.push<void>(
        at(tester, from),
        const StubPage('calendar settings'),
        destination: _calendarSettings,
      ),
    );

    for (final atTopic in [false, true]) {
      final from = atTopic ? 'topic' : 'guide';
      testWidgets('a page of Settings asked for from its $from: the guide '
          'closes and the pane shows that page, asked before it goes', (
        tester,
      ) async {
        await openSettings(tester);
        held.isDirty = true;
        await openGuide(tester, atTopic: atTopic);

        ask(tester, from);
        await tester.pumpAndSettle();
        await answer(tester, mayGo: false);
        expect(find.text('page $from').hitTestable(), findsOneWidget);
        expect(panel().pages.section, _editor);

        ask(tester, from);
        await tester.pumpAndSettle();
        await answer(tester, mayGo: true);
        expect(held.asked, 2);
        expect(find.text('page guide', skipOffstage: false), findsNothing);
        expect(
          find.text('page calendar settings').hitTestable(),
          findsOneWidget,
        );
        expect(panel().isCurrent, isTrue);
      });
    }

    testWidgets('a page of Settings asked for while the pane is in the middle '
        'of a step: the guide stays, and the alert sounds', (tester) async {
      await openSettings(tester, isInStep: true);
      await openGuide(tester);
      ask(tester, 'guide');
      await tester.pumpAndSettle();
      expect(alerts, 1);
      expect(find.text('page guide').hitTestable(), findsOneWidget);
      expect(panel().pages.section, _editor);
    });

    testWidgets('the page that the pane shows already is asked nothing', (
      tester,
    ) async {
      await openSettings(tester);
      held.isDirty = true;
      await openGuide(tester);
      unawaited(
        AppNavigator.push<void>(
          at(tester, 'guide'),
          const StubPage('a second'),
          destination: _editor,
        ),
      );
      await tester.pumpAndSettle();
      expect((held.asked, held.isDirty), (0, true));
      expect(find.text('page of settings').hitTestable(), findsOneWidget);
    });

    testWidgets('with a sheet of the pane under the guide, Settings asked for '
        'opens over both', (tester) async {
      await openSettings(tester);
      await openSheet(tester, 'of settings');
      await openGuide(tester);
      ask(tester, 'guide');
      await tester.pumpAndSettle();
      expect(find.text('page calendar settings'), findsOneWidget);
      expect(panel().pages.section, _editor);
      shell.navigator.pop();
      guides().close();
      await tester.pumpAndSettle();
      expect(find.text('typed in a sheet'), findsOneWidget);
      expect(panel().isCurrent, isFalse);
    });

    testWidgets('closing it leads back to the pane as it was, which is asked '
        'nothing', (tester) async {
      await openSettings(tester);
      held.isDirty = true;
      await openGuide(tester, atTopic: true);
      expect(shell.routes.pushed.whereType<GuidePanelRoute>(), hasLength(1));
      expect(find.text('page topic').hitTestable(), findsOneWidget);
      guides().close();
      await tester.pumpAndSettle();
      expect((held.asked, held.isDirty), (0, true));
      expect(find.text('page of settings').hitTestable(), findsOneWidget);
    });
  });

  testWidgets('a second tap while the pane under a guide is asked takes the '
      'first one\'s place', (tester) async {
    await openSettings(tester, beneath: const [calendarPlace]);
    await openOver(
      tester,
      place: const NavDestination(NavDestinationKind.calendarGuide),
    );
    held.isDirty = true;
    unawaited(AppNavigator.toCalendarOccurrence(day: _day, eventId: 'e1'));
    await tester.pumpAndSettle();
    unawaited(AppNavigator.toCalendarOccurrence(day: _day, eventId: 'e2'));
    await tester.pumpAndSettle();
    await answer(tester, mayGo: true);
    expect(held.asked, 1);
    expect(AppNavigator.pendingCalendarOccurrence.value?.eventId, 'e2');
    expect((panel().isActive, guides().isActive), (false, false));
  });

  group('Settings over a guide', () {
    Future<void> openGuides(WidgetTester tester) async {
      await shell.pump(tester);
      unawaited(shell.open(calendarPlace));
      unawaited(AppNavigator.toGuideHub(at(tester, 'root')));
      await tester.pumpAndSettle();
      unawaited(shell.open(_editor, page: HoldingPage(held)));
      await tester.pumpAndSettle();
    }

    testWidgets('the window is dimmed once, by the panel beneath them all', (
      tester,
    ) async {
      /// The dims that are painted over the window, bottom first.
      List<Color> dims() => [
        for (final barrier in tester.widgetList<ModalBarrier>(
          find.byType(ModalBarrier),
        ))
          if (barrier.color case final color? when color.a > 0) color,
      ];
      final dim = [
        Colors.black.withValues(alpha: ShellMetrics.panelScrimOpacity),
      ];

      await shell.pump(tester);
      expect(dims(), isEmpty);
      unawaited(AppNavigator.toGuideHub(at(tester, 'root')));
      await tester.pumpAndSettle();
      expect(dims(), dim);

      unawaited(shell.open(_editor, page: HoldingPage(held)));
      await tester.pumpAndSettle();
      unawaited(
        AppNavigator.push<void>(
          at(tester, 'of settings'),
          const StubPage('second'),
          destination: const NavDestination(NavDestinationKind.syncGuide),
        ),
      );
      await tester.pumpAndSettle();
      expect(
        shell.routes.pushed.whereType<SplitPanelRoute>().where(
          (panel) => panel.isActive,
        ),
        hasLength(3),
      );
      expect(dims(), dim);

      // A click outside is still heard by the one on top, and by it alone.
      for (final panel in [guides(), panel()]) {
        await tester.tapAt(const Offset(99, 700));
        await tester.pumpAndSettle();
        expect(panel.isActive, isFalse);
        expect(dims(), dim);
      }
      await tester.tapAt(const Offset(99, 700));
      await tester.pumpAndSettle();
      expect(dims(), isEmpty);
    });

    testWidgets('closing them leads back to the guide', (tester) async {
      await openGuides(tester);
      expect(panel().isCurrent, isTrue);
      panel().close();
      await tester.pumpAndSettle();
      expect(guides().isCurrent, isTrue);
    });

    testWidgets('a guide asked for from there lies over them, closing it '
        'leads back to the pane, and a page of Settings asked for from it '
        'closes that one alone', (tester) async {
      await openGuides(tester);
      final beneath = guides();
      const sync = NavDestination(NavDestinationKind.syncGuide);
      Future<void> openSecond() async {
        unawaited(
          AppNavigator.push<void>(
            at(tester, 'of settings'),
            const StubPage('second'),
            destination: sync,
          ),
        );
        await tester.pumpAndSettle();
        expect(guides().pages.section, sync);
        expect(guides().isCurrent, isTrue);
      }

      await openSecond();
      guides().close();
      await tester.pumpAndSettle();
      expect(find.text('page of settings').hitTestable(), findsOneWidget);

      await openSecond();
      unawaited(
        AppNavigator.push<void>(
          at(tester, 'second'),
          const StubPage('calendar settings'),
          destination: _calendarSettings,
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('page calendar settings').hitTestable(), findsOneWidget);
      expect(beneath.isActive, isTrue);
    });

    testWidgets('the platform\'s tap asks the pane once: a no keeps both, a '
        'yes lets both go', (tester) async {
      await openGuides(tester);
      held.isDirty = true;
      unawaited(AppNavigator.toCalendarOccurrence(day: _day, eventId: 'e1'));
      await tester.pumpAndSettle();
      await answer(tester, mayGo: false);
      expect((panel().isCurrent, guides().isActive), (true, true));

      unawaited(AppNavigator.toCalendarOccurrence(day: _day, eventId: 'e1'));
      await tester.pumpAndSettle();
      await answer(tester, mayGo: true);
      expect(held.asked, 2);
      expect((panel().isActive, guides().isActive), (false, false));
      expect(shell.controller.isInFront, isTrue);
      expect(AppNavigator.pendingCalendarOccurrence.value?.eventId, 'e1');
    });
  });

  testWidgets('a partner\'s event that leaves under the panel takes its own '
      'sheet, and neither the panel nor what the pane holds', (tester) async {
    final changes = StreamController<CalendarEvent?>();
    addTearDown(changes.close);
    await shell.pump(tester);
    SharedEventExit? exit;
    unawaited(
      SharedEventSheet.show(
        at(tester, 'root'),
        event: CalendarEvent(
          id: 'p1',
          title: 'Night shift',
          categoryId: 'shifts',
          startDate: _day,
          fromPartner: true,
        ),
        day: _day,
        partner: const PartnerLook(name: 'Maria'),
        changes: changes.stream,
      ).then((result) => exit = result),
    );
    await tester.pumpAndSettle();
    unawaited(shell.open(_editor, page: HoldingPage(held)));
    await tester.pumpAndSettle();
    held.isDirty = true;

    changes.add(null);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(exit, isA<SharedEventGone>());
    expect(find.byType(SharedEventSheet, skipOffstage: false), findsNothing);
    expect((held.asked, held.isDirty), (0, true));
    expect(find.text('page of settings').hitTestable(), findsOneWidget);
  });

  testWidgets('a menu command is on with Settings in front where it does '
      'something, and off otherwise; so it is with the guides over them', (
    tester,
  ) async {
    await openSettings(tester);
    addTearDown(
      AppCommands.instance.publishBase(
        appWideCommands(window: MacWindow.instance, zoom: TextZoom.instance),
      ),
    );
    Set<AppCommandId> enabled() => {
      for (final MapEntry(key: id, value: binding)
          in AppCommands.instance.read().entries)
        if (binding.read().isEnabled) id,
    };
    const always = {
      AppCommandId.about,
      AppCommandId.closeWindow,
      AppCommandId.showWindow,
      AppCommandId.zoomIn,
      AppCommandId.zoomOut,
      AppCommandId.actualSize,
    };
    expect(enabled(), {...always, AppCommandId.howToUse});
    expect(listed(ShellColumn.list), ['allNotes']);
    expect(find.bySemanticsIdentifier(SemanticsIds.settingsPanel), findsOne);

    unawaited(AppNavigator.toGuideHub(at(tester, 'of settings')));
    await tester.pumpAndSettle();
    expect(enabled(), always, reason: 'a guide has nothing to go back to');
    unawaited(
      AppNavigator.push<void>(
        tester.element(find.byType(CalendarGuidePage)),
        const StubPage('topic'),
        kind: UnstampedPage.guideTopic,
      ),
    );
    await tester.pumpAndSettle();
    expect(enabled(), {...always, AppCommandId.goBack});
    guides().close();
    await tester.pumpAndSettle();
    expect(enabled(), contains(AppCommandId.howToUse));
  });
}
