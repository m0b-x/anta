import 'dart:async';
import 'dart:ui' show PointerDeviceKind, Tristate;

import 'package:anta/constants/app_colors.dart';
import 'package:anta/constants/semantics_ids.dart';
import 'package:anta/constants/shell_metrics.dart';
import 'package:anta/l10n/app_localizations.dart';
import 'package:anta/l10n/app_localizations_de.dart';
import 'package:anta/l10n/app_localizations_en.dart';
import 'package:anta/models/nav_destination.dart';
import 'package:anta/models/settings_catalogue.dart';
import 'package:anta/services/app_navigator.dart';
import 'package:anta/services/page_seat.dart';
import 'package:anta/services/shell_controller.dart';
import 'package:anta/widgets/app_sidebar.dart';
import 'package:anta/widgets/form_sheet_presenter.dart';
import 'package:anta/widgets/overlay_snackbar.dart';
import 'package:anta/widgets/route_subscription.dart';
import 'package:anta/widgets/settings_panel.dart';
import 'package:anta/widgets/split_panel.dart';
import 'package:anta/widgets/unified_app_bars.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../goldens/support/golden_fonts.dart';
import 'support/layout_errors.dart';
import 'support/shell_harness.dart';

const _one = NavDestination(NavDestinationKind.calendarSettings);
const _two = NavDestination(NavDestinationKind.fastingSettings);
const _below = NavDestination(NavDestinationKind.reportSettings);

/// The frame with three rows of its own, so that no page needs a service: two
/// pages and, between them, a row that opens something else.
class _Panel extends SplitPanelRoute {
  _Panel({this.first})
    : super(
        road: [(page: first ?? const _Page('one'), destination: _one)],
        places: settingsPlaces,
      );

  final Widget? first;
  int opened = 0;

  @override
  String get identifier => SemanticsIds.settingsPanel;

  @override
  Listenable get rowsChange => _never;
  static final ValueNotifier<int> _never = ValueNotifier(0);

  @override
  String title(AppLocalizations l10n) => 'Panel';

  @override
  List<SplitPanelGroup> groups(AppLocalizations l10n) => [
    (
      label: 'Group',
      rows: [
        SplitPanelRow.page(
          identifier: 'row-one',
          icon: Icons.looks_one_rounded,
          label: 'Row one',
          place: _one,
          page: () => const _Page('one'),
        ),
        SplitPanelRow.opens(
          identifier: 'row-other',
          icon: Icons.palette_rounded,
          label: 'Row other',
          onOpen: (_) => opened++,
        ),
        SplitPanelRow.page(
          identifier: 'row-two',
          icon: Icons.looks_two_rounded,
          label: 'Row two',
          place: _two,
          page: () => const _Page('two'),
        ),
      ],
    ),
  ];
}

/// A settings page with a field, whose words [asks] about when they would go.
class _Page extends StatefulWidget {
  const _Page(this.name, {this.asks, this.log, this.action});

  final String name;
  final _Asks? asks;
  final List<String>? log;
  final Widget? action;

  @override
  State<_Page> createState() => _PageState();
}

/// A page's answer, and how often it was asked for one.
class _Asks {
  _Asks(this.answer);

  FutureOr<bool> Function() answer;
  bool isDirty = true;
  final List<LeaveReason> reasons = [];
}

class _PageState extends State<_Page> with RouteAware {
  VoidCallback? _release;

  @override
  void initState() {
    super.initState();
    if (widget.asks case final asks?) {
      _release = PageSeat.of(context)!.guard(
        isClean: () => !asks.isDirty,
        ask: (reason) async {
          asks.reasons.add(reason);
          final mayGo = await asks.answer();
          if (mayGo) asks.isDirty = false;
          return mayGo;
        },
      );
    }
  }

  @override
  void dispose() {
    _release?.call();
    super.dispose();
  }

  void _say(String what) => widget.log?.add('${widget.name} $what');

  @override
  void didPush() => _say('push');
  @override
  void didPushNext() => _say('covered');
  @override
  void didPopNext() => _say('shown');
  @override
  void didPop() => _say('left');

  @override
  Widget build(BuildContext context) => RouteSubscription(
    observer: this,
    child: Scaffold(
      appBar: SettingsAppBar(
        title: 'Title ${widget.name}',
        actions: [?widget.action],
      ),
      body: Column(
        children: [
          Text('page ${widget.name}'),
          TextField(key: ValueKey('field ${widget.name}')),
        ],
      ),
    ),
  );
}

void main() {
  final l10n = AppLocalizationsEn();
  late ShellHarness shell;

  setUpAll(() async {
    await loadGoldenFonts();
    await loadMacFontStandIn();
  });

  setUp(() {
    SettingsPanelRoute.forgetLastLeft();
    shell = ShellHarness(root: const _Page('root'));
  });

  Finder id(String identifier) => find.bySemanticsIdentifier(identifier);
  Finder panel() => id(SemanticsIds.settingsPanel);
  final close = find.byTooltip(l10n.close);
  BuildContext at(WidgetTester tester, String page) =>
      tester.element(find.text('page $page'));

  Future<_Panel> open(
    WidgetTester tester, {
    Widget? first,
    Size surface = const Size(1280, 800),
  }) async {
    await shell.pump(tester, surface: surface);
    final route = _Panel(first: first);
    unawaited(route.open(shell.navigator));
    await tester.pumpAndSettle();
    return route;
  }

  Future<void> press(WidgetTester tester, LogicalKeyboardKey key) async {
    await tester.sendKeyEvent(key);
    await tester.pumpAndSettle();
  }

  List<String> pagesOf(SplitPanelRoute route) => [
    for (final entry in route.pages.stackOf(ShellColumn.detail))
      entry.destination?.kind.name ?? 'unstamped',
  ];

  /// What a page of the pane opens, by the app's own push.
  void openFrom(
    WidgetTester tester,
    String page,
    Widget opened, {
    NavDestination? to = _below,
    UnstampedPage? kind,
  }) => unawaited(
    AppNavigator.push<void>(
      at(tester, page),
      opened,
      destination: to,
      kind: kind,
    ),
  );

  group('the frame', () {
    testWidgets('stands over the window by the sizes of the spec, and in a '
        'small one clear of its sides', (tester) async {
      await open(tester);
      expect(tester.getRect(panel()), const Rect.fromLTWH(260, 56, 760, 560));
      expect(
        tester.getRect(id('row-one')).left,
        260 + ShellMetrics.sidebarInset,
      );
      expect(tester.getSize(find.byType(_Page).last).width, 760 - 220);
      expect(find.byType(AppSidebar), findsOneWidget, reason: 'in sight');
      expect(tester.takeException(), isNull);

      tester.view.physicalSize = const Size(700, 480);
      await tester.pumpAndSettle();
      expect(tester.getRect(panel()), const Rect.fromLTWH(24, 56, 652, 400));
      expect(
        MediaQuery.sizeOf(at(tester, 'one')).width,
        652 - 220,
        reason: 'a page lays out by its pane',
      );
    });

    testWidgets('a row shows its page, and is the one marked selected', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      final route = await open(tester);
      bool isSelected(String row) =>
          tester
              .getSemantics(id(row))
              .getSemanticsData()
              .flagsCollection
              .isSelected ==
          Tristate.isTrue;
      expect((isSelected('row-one'), isSelected('row-two')), (true, false));

      await tester.tap(id('row-two'));
      await tester.pumpAndSettle();
      expect(find.text('page two'), findsOneWidget);
      expect(find.text('page one', skipOffstage: false), findsNothing);
      expect((isSelected('row-one'), isSelected('row-two')), (false, true));
      expect(route.isActive, isTrue);

      await tester.tap(id('row-other'));
      await tester.pumpAndSettle();
      expect(route.opened, 1);
      expect((isSelected('row-other'), isSelected('row-two')), (false, true));
      semantics.dispose();
    });

    testWidgets('the arrows move through the column and the pane follows; a '
        'row without a page waits for Return; Tab goes to the pane', (
      tester,
    ) async {
      final route = await open(tester);

      await press(tester, LogicalKeyboardKey.arrowDown);
      expect(pagesOf(route), ['calendarSettings'], reason: 'none of its own');
      expect(route.opened, 0);
      await press(tester, LogicalKeyboardKey.enter);
      expect(route.opened, 1);
      await press(tester, LogicalKeyboardKey.arrowDown);
      expect(pagesOf(route), ['fastingSettings']);
      await press(tester, LogicalKeyboardKey.arrowDown);
      expect(pagesOf(route), ['fastingSettings'], reason: 'the last row');
      await press(tester, LogicalKeyboardKey.arrowUp);
      await press(tester, LogicalKeyboardKey.arrowUp);
      expect(pagesOf(route), ['calendarSettings']);

      await press(tester, LogicalKeyboardKey.tab);
      final field = tester.state<EditableTextState>(
        find.descendant(
          of: find.byKey(const ValueKey('field one')),
          matching: find.byType(EditableText),
        ),
      );
      expect(field.widget.focusNode.hasFocus, isTrue);
      await press(tester, LogicalKeyboardKey.arrowDown);
      expect(pagesOf(route), ['calendarSettings'], reason: 'the field has it');
    });

    testWidgets('a row that is clicked keeps the keys in the column, wherever '
        'they were', (tester) async {
      final route = await open(tester);
      openFrom(tester, 'one', const _Page('below'));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('field below')));
      await tester.pumpAndSettle();

      await tester.tap(id('row-two'));
      await tester.pumpAndSettle();
      expect(pagesOf(route), ['fastingSettings']);
      await press(tester, LogicalKeyboardKey.arrowUp);
      await press(tester, LogicalKeyboardKey.arrowUp);
      expect(pagesOf(route), ['calendarSettings']);
    });

    testWidgets('the arrows go on from the page that a row inside the pane '
        'opened, and not from the row they were on', (tester) async {
      final route = await open(tester);
      await press(tester, LogicalKeyboardKey.arrowDown);
      expect(pagesOf(route), ['calendarSettings'], reason: 'on the other row');

      openFrom(tester, 'one', const _Page('two'), to: _two);
      await tester.pumpAndSettle();
      expect(pagesOf(route), ['fastingSettings']);
      await press(tester, LogicalKeyboardKey.arrowUp);
      expect(pagesOf(route), ['fastingSettings'], reason: 'the other row');
      await press(tester, LogicalKeyboardKey.arrowUp);
      expect(pagesOf(route), ['calendarSettings']);
    });

    for (final (locale, name) in [
      (const Locale('en'), 'en'),
      (const Locale('de'), 'de'),
      (const Locale('ro'), 'ro'),
    ]) {
      for (final surface in const [Size(700, 480), Size(1280, 800)]) {
        testWidgets('Settings fits at ${surface.width} in $name at zoom 2.0, '
            'every row whole', (tester) async {
          final errors = await layoutErrorsDuring(() async {
            await shell.pump(
              tester,
              surface: surface,
              locale: locale,
              builder: (context, child) => MediaQuery(
                data: MediaQuery.of(
                  context,
                ).copyWith(textScaler: const TextScaler.linear(2)),
                child: child!,
              ),
            );
            unawaited(shell.open(_one, page: const _Page('one')));
            await tester.pumpAndSettle();
            openFrom(
              tester,
              'one',
              _Page(
                'below',
                action: IconButton(
                  onPressed: () {},
                  icon: const Icon(Icons.add_rounded),
                ),
              ),
            );
            await tester.pumpAndSettle();
          });
          expect(errors, isEmpty);
          final column = tester.getRect(panel()).left + 220;
          for (final text
              in find
                  .descendant(
                    of: id(SemanticsIds.settingsHubRow('syncSettings')),
                    matching: find.byType(Text),
                  )
                  .evaluate()) {
            final box = text.renderObject! as RenderBox;
            expect(
              box.localToGlobal(Offset(box.size.width, 0)).dx,
              lessThanOrEqualTo(column),
            );
          }
        });
      }
    }
  });

  group('the column of Settings', () {
    Future<void> openSmall(
      WidgetTester tester, {
      required Locale locale,
      required double textScale,
    }) async {
      await shell.pump(
        tester,
        surface: const Size(700, 480),
        locale: locale,
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(
            context,
          ).copyWith(textScaler: TextScaler.linear(textScale)),
          child: child!,
        ),
      );
      final route = SettingsPanelRoute.at(const _Page('one'), _one);
      unawaited(route.open(shell.navigator));
      await tester.pumpAndSettle();
    }

    /// Where each line of each row's label starts, row by row.
    List<List<double>> linesOfRows(WidgetTester tester) => [
      for (final row in SettingsHubRow.values)
        if (id(row.identifier).evaluate().isNotEmpty)
          () {
            final label = tester.renderObject<RenderParagraph>(
              find.descendant(
                of: find.descendant(
                  of: id(row.identifier),
                  matching: find.byType(Text),
                ),
                matching: find.byType(RichText),
              ),
            );
            final tops = {
              for (final box in label.getBoxesForSelection(
                TextSelection(
                  baseOffset: 0,
                  extentOffset: label.text.toPlainText().length,
                ),
              ))
                label.localToGlobal(Offset(0, box.top)).dy,
            };
            return tops.toList()..sort();
          }(),
    ];

    testWidgets('a label of several lines is one row at twice the text: the '
        'next one is farther off than its own lines are', (tester) async {
      await openSmall(tester, locale: const Locale('de'), textScale: 2);
      final rows = linesOfRows(tester)
        ..sort((a, b) => a.first.compareTo(b.first));
      final wrapped = rows.where((lines) => lines.length > 1);
      expect(wrapped, isNotEmpty);
      final pitch = wrapped.first[1] - wrapped.first[0];
      for (final (index, next) in rows.skip(1).indexed) {
        expect(
          next.first - rows[index].last,
          greaterThanOrEqualTo(pitch + 12),
          reason: 'after row $index',
        );
      }
    });

    testWidgets('a row of one line stays 28 high at the usual size', (
      tester,
    ) async {
      await openSmall(tester, locale: const Locale('en'), textScale: 1);
      expect(
        tester.getSize(id(SemanticsIds.settingsHubRow('settings'))).height,
        28,
      );
    });

    testWidgets('a line is under the search field while rows lie under it', (
      tester,
    ) async {
      await openSmall(tester, locale: const Locale('de'), textScale: 2);
      final list = find.ancestor(
        of: id(SemanticsIds.settingsHubRow('settings')),
        matching: find.byType(Scrollable),
      );
      bool hasLine() => tester
          .widgetList<DecoratedBox>(
            find.ancestor(of: list, matching: find.byType(DecoratedBox)),
          )
          .any(
            (box) => switch (box.decoration) {
              BoxDecoration(border: Border(:final top)) =>
                top.width == ShellMetrics.columnHairline &&
                    top.color ==
                        Theme.of(tester.element(list)).colorScheme.rowDivider,
              _ => false,
            },
          );
      final position = tester.state<ScrollableState>(list).position;
      position.jumpTo(0);
      await tester.pumpAndSettle();
      expect(hasLine(), isFalse);
      position.jumpTo(40);
      await tester.pumpAndSettle();
      expect(hasLine(), isTrue);

      // One row found lies under nothing.
      await tester.enterText(
        find.descendant(
          of: id(SemanticsIds.settingsHubSearch),
          matching: find.byType(EditableText),
          matchRoot: true,
        ),
        AppLocalizationsDe().languageSettings,
      );
      await tester.pumpAndSettle();
      expect(list, findsNothing);
      await tester.pumpWidget(const SizedBox.shrink());
    });
  });

  testWidgets('a small window opened from a row of the pane stands beside that '
      'row, in the app\'s window; Esc closes it and not the panel', (
    tester,
  ) async {
    final route = await open(
      tester,
      surface: const Size(700, 480),
      first: _Page(
        'one',
        action: Builder(
          builder: (row) => TextButton(
            onPressed: () => showFormSheet<void>(
              row,
              kind: FormSheetKind.subSheet,
              anchor: row,
              builder: (_) =>
                  const SizedBox(height: 160, child: Text('the small window')),
            ),
            child: const Text('a row'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('a row'));
    await tester.pumpAndSettle();
    final sheet = find.text('the small window');
    final popover = ModalRoute.of(tester.element(sheet));
    expect(popover, isA<FormPopoverRoute<void>>());
    final card = tester.getRect(id(SemanticsIds.popover));
    final row = tester.getRect(find.widgetWithText(TextButton, 'a row'));
    expect(card.overlaps(row), isFalse, reason: 'the row stays in sight');
    expect(
      (Offset.zero & const Size(700, 480)).expandToInclude(card),
      Offset.zero & const Size(700, 480),
    );
    expect(
      card.inflate(ShellMetrics.popoverGap + 1).overlaps(row),
      isTrue,
      reason: 'at the row, not in the middle of the window',
    );

    await press(tester, LogicalKeyboardKey.escape);
    expect(sheet, findsNothing);
    expect(route.isActive, isTrue);
    expect(find.text('page one'), findsOneWidget);
  });

  group('the stack', () {
    testWidgets('what a page opens lies over it in the pane, with a stamp or '
        'without, and a sheet and a dialog over the panel', (tester) async {
      final route = await open(tester);
      final routes = shell.routes.pushed.length;

      openFrom(tester, 'one', const _Page('below'));
      await tester.pumpAndSettle();
      openFrom(
        tester,
        'below',
        const _Page('deepest'),
        to: null,
        kind: UnstampedPage.shortcutEditor,
      );
      await tester.pumpAndSettle();

      expect(pagesOf(route), [
        'calendarSettings',
        'reportSettings',
        'unstamped',
      ]);
      expect(shell.routes.pushed, hasLength(routes), reason: 'no route');
      expect(find.text('page deepest'), findsOneWidget);
      expect(find.text('page below'), findsNothing);

      unawaited(
        showDialog<void>(
          context: at(tester, 'deepest'),
          builder: (_) => const AlertDialog(content: Text('dialog')),
        ),
      );
      await tester.pumpAndSettle();
      expect(
        Navigator.of(tester.element(find.text('dialog'))),
        shell.navigator,
      );
      await press(tester, LogicalKeyboardKey.escape);
      expect(find.text('dialog'), findsNothing);
      expect(find.text('page deepest'), findsOneWidget, reason: 'it alone');
    });

    testWidgets('the way back, ⌘[ and Go ▸ Back take one page of the pane, and '
        'never the panel', (tester) async {
      final route = await open(tester);
      openFrom(tester, 'one', const _Page('below'));
      await tester.pumpAndSettle();
      openFrom(
        tester,
        'below',
        const _Page('deepest'),
        to: null,
        kind: UnstampedPage.vocabularyEditor,
      );
      await tester.pumpAndSettle();
      expect(AppNavigator.canGoBack, isTrue);

      await tester.tap(id(SemanticsIds.settingsPaneBack));
      await tester.pumpAndSettle();
      expect(pagesOf(route), ['calendarSettings', 'reportSettings']);
      expect(await AppNavigator.goBack(), isTrue);
      await tester.pumpAndSettle();
      expect(pagesOf(route), ['calendarSettings']);

      expect(AppNavigator.canGoBack, isFalse);
      expect(await AppNavigator.goBack(), isFalse);
      await tester.pumpAndSettle();
      expect(panel(), findsOneWidget);
    });

    testWidgets('a page that leaves by itself hands its result over, and the '
        'panel stays', (tester) async {
      await open(tester);
      Object? answer;
      unawaited(
        AppNavigator.push<String>(
          at(tester, 'one'),
          const _Page('below'),
          destination: _below,
        ).then((value) => answer = value),
      );
      await tester.pumpAndSettle();

      AppNavigator.pop(at(tester, 'below'), 'done');
      await tester.pumpAndSettle();
      expect(answer, 'done');
      expect(panel(), findsOneWidget);

      // A raw one too many, as a sheet's may be, is refused.
      shell.navigator.pop();
      await tester.pumpAndSettle();
      expect(panel(), findsOneWidget);
    });

    testWidgets('a pop that asked no page is refused, once a turn', (
      tester,
    ) async {
      final asks = _Asks(() => true);
      final route = await open(tester, first: _Page('one', asks: asks));
      for (var i = 0; i < 3; i++) {
        shell.navigator.pop();
        await tester.pumpAndSettle();
      }
      expect(route.isCurrent, isTrue);
      expect(find.text('page one'), findsOneWidget);
      expect(asks.reasons, isEmpty);
      expect(tester.takeException(), isNull);
    });

    testWidgets('a popUntil to a route beneath that asked no page ends: the '
        'panel goes with it, and the rule is named', (tester) async {
      final asks = _Asks(() => true);
      final route = await open(tester, first: _Page('one', asks: asks));
      shell.navigator.popUntil((route) => route.isFirst);
      expect(
        tester.takeException(),
        isA<AssertionError>().having(
          (error) => '${error.message}',
          'message',
          contains('ShellController.leaveAll'),
        ),
      );
      await tester.pumpAndSettle();
      expect(route.isActive, isFalse);
      expect(find.text('page root'), findsOneWidget);
      expect(asks.reasons, isEmpty);
    });

    testWidgets('a message of a page in the pane is the window\'s', (
      tester,
    ) async {
      await open(tester);
      expect(SnackbarArea.of(at(tester, 'one')), SnackbarArea.window);
    });
  });

  group('one panel', () {
    SettingsPanelRoute settings() =>
        shell.routes.pushed.whereType<SettingsPanelRoute>().last;

    testWidgets('a call from the window opens it at its page, the next goes '
        'there, and each caller hears once, as the panel closes', (
      tester,
    ) async {
      await shell.pump(tester);
      final heard = <String>[];
      void call(String name, NavDestination to) => unawaited(
        AppNavigator.push<void>(
          at(tester, 'root'),
          _Page(name),
          destination: to,
        ).then((_) => heard.add(name)),
      );
      call('one', _one);
      await tester.pumpAndSettle();
      expect(pagesOf(settings()), ['calendarSettings']);

      // From elsewhere, with no context of the pane.
      for (final (name, to) in [('two', _two), ('one', _one), ('one', _one)]) {
        unawaited(
          shell.open(to, page: _Page(name)).then((_) => heard.add('a')),
        );
        await tester.pumpAndSettle();
      }
      expect(shell.routes.pushed.whereType<SettingsPanelRoute>(), hasLength(1));
      expect(pagesOf(settings()), ['calendarSettings']);

      await tester.tap(id(SemanticsIds.settingsHubRow('calendarSettings')));
      openFrom(tester, 'one', const _Page('below'));
      await tester.pumpAndSettle();
      expect(heard, isEmpty, reason: 'whatever is looked at in between');

      await tester.tap(close);
      await tester.pumpAndSettle();
      expect(panel(), findsNothing);
      expect(heard, ['one', 'a', 'a', 'a']);
      await tester.pumpAndSettle();
      expect(heard, hasLength(4));
    });

    testWidgets('a deeper page asked for from elsewhere comes with the page it '
        'lies on', (tester) async {
      await shell.pump(tester);
      unawaited(shell.open(_two, page: const _Page('two')));
      await tester.pumpAndSettle();

      unawaited(shell.open(_below, page: const _Page('below')));
      // No frame after it: the page beneath is the app's own.
      expect(pagesOf(settings()), ['calendarSettings', 'reportSettings']);
      await tester.pumpWidget(const SizedBox.shrink());
    });

    testWidgets('with a sheet over the panel it is not moved from beneath: the '
        'page goes over the window, and a row pressed meanwhile does nothing', (
      tester,
    ) async {
      await shell.pump(tester);
      unawaited(shell.open(_one, page: const _Page('one')));
      await tester.pumpAndSettle();
      unawaited(
        showDialog<void>(
          context: at(tester, 'one'),
          builder: (_) => const AlertDialog(content: Text('sheet')),
        ),
      );
      await tester.pumpAndSettle();

      final row = tester.widget<InkWell>(
        find.descendant(
          of: id(SemanticsIds.settingsHubRow('fastingSettings')),
          matching: find.byType(InkWell),
        ),
      );
      row.onTap!();
      settings().close();
      await tester.pumpAndSettle();
      expect(pagesOf(settings()), ['calendarSettings']);
      expect(find.text('sheet'), findsOneWidget);

      var isBack = false;
      unawaited(
        shell.open(_two, page: const _Page('two')).then((_) => isBack = true),
      );
      await tester.pumpAndSettle();
      expect(pagesOf(settings()), ['calendarSettings']);
      expect(find.text('page two'), findsOneWidget);
      expect(shell.routes.pushed.last, isA<MaterialPageRoute<Object?>>());

      shell.navigator.pop();
      await tester.pumpAndSettle();
      expect(isBack, isTrue);
      expect(find.text('sheet'), findsOneWidget, reason: 'nothing is lost');
    });
  });

  group('a road to a page under the panel', () {
    testWidgets('a notice\'s View, with the Sync & sharing page beneath: that '
        'is asked for its Sharing page once the panel may go', (tester) async {
      addTearDown(() => AppNavigator.sharingRequested.value = false);
      await shell.pump(tester);
      unawaited(
        shell.navigator.push(
          MaterialPageRoute<void>(
            settings: const RouteSettings(
              arguments: NavDestination(NavDestinationKind.syncSettings),
            ),
            builder: (_) => const StubPage('sync'),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final asks = _Asks(() => false);
      final route = _Panel(first: _Page('one', asks: asks));
      unawaited(route.open(shell.navigator));
      await tester.pumpAndSettle();
      unawaited(
        shell.open(overWindowPlace, page: const StubPage('over the panel')),
      );
      await tester.pumpAndSettle();
      Future<void> view() async {
        unawaited(
          AppNavigator.toSyncSettings(
            at(tester, 'over the panel'),
            openSharing: true,
          ),
        );
        await tester.pumpAndSettle();
      }

      await view();
      expect(asks.reasons, hasLength(1));
      expect(AppNavigator.sharingRequested.value, isFalse);
      expect(find.text('page over the panel'), findsOneWidget);
      expect(route.isActive, isTrue);

      asks.answer = () => true;
      await view();
      expect(AppNavigator.sharingRequested.value, isTrue);
      expect(find.text('page sync'), findsOneWidget);
      expect(route.isActive, isFalse);
      expect(tester.takeException(), isNull);
    });

    testWidgets('with a second panel over the first, each is asked, the top '
        'one first, and either no keeps both', (tester) async {
      final lower = _Asks(() => false);
      final first = await open(tester, first: _Page('one', asks: lower));
      final upper = _Asks(() => false);
      final second = _Panel(first: _Page('two', asks: upper));
      unawaited(second.open(shell.navigator));
      await tester.pumpAndSettle();
      unawaited(
        shell.open(overWindowPlace, page: const StubPage('over the panels')),
      );
      await tester.pumpAndSettle();
      Future<void> go() async {
        unawaited(AppNavigator.popToAncestor(at(tester, 'over the panels')));
        await tester.pumpAndSettle();
      }

      void expectAsked(int ofUpper, int ofLower) => expect(
        (upper.reasons.length, lower.reasons.length),
        (ofUpper, ofLower),
      );

      await go();
      expectAsked(1, 0);
      upper.answer = () => true;
      await go();
      expectAsked(2, 1);
      expect((first.isActive, second.isActive), (true, true));
      expect(find.text('page over the panels'), findsOneWidget);

      lower.answer = () => true;
      await go();
      expectAsked(2, 2);
      expect((first.isActive, second.isActive), (false, false));
      expect(find.text('page root'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('leaves the panel where it is, and its page with it, until '
        'that page has said yes', (tester) async {
      await shell.pump(tester);
      unawaited(shell.open(allNotesPlace));
      await tester.pumpAndSettle();
      final asks = _Asks(() => false);
      unawaited(shell.open(_one, page: _Page('one', asks: asks)));
      await tester.pumpAndSettle();
      unawaited(
        shell.open(overWindowPlace, page: const StubPage('over the panel')),
      );
      await tester.pumpAndSettle();
      final route = shell.routes.pushed.whereType<SettingsPanelRoute>().single;

      BuildContext over() => at(tester, 'over the panel');
      AppNavigator.popUntilFirst(over());
      await tester.pumpAndSettle();
      unawaited(AppNavigator.popToAncestor(over()));
      await tester.pumpAndSettle();
      expect(find.text('page over the panel'), findsOneWidget);
      expect(shell.controller.section, allNotesPlace);
      expect(route.isActive, isTrue);
      expect(asks.reasons, [LeaveReason.closed, LeaveReason.closed]);

      asks.answer = () => true;
      AppNavigator.popUntilFirst(over());
      await tester.pumpAndSettle();
      expect(route.isActive, isFalse);
      expect(shell.controller.section, isNull);
      expect(find.text('page root'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });

  group('every way out', () {
    /// Each way, and whether the panel closes by it.
    final ways = <String, (bool, Future<void> Function(WidgetTester, _Panel))>{
      '✕': (true, (tester, _) => tester.tap(close)),
      'Esc': (
        true,
        (tester, _) async => tester.sendKeyEvent(LogicalKeyboardKey.escape),
      ),
      'a click outside': (
        true,
        (tester, _) => tester.tapAt(const Offset(100, 700)),
      ),
      'another row': (false, (tester, _) => tester.tap(id('row-two'))),
      'an arrow': (
        false,
        (tester, route) async {
          await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
          await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
        },
      ),
      'the way back': (
        false,
        (tester, _) => tester.tap(id(SemanticsIds.settingsPaneBack)),
      ),
      'a menu\'s Back': (
        false,
        (tester, _) async => unawaited(AppNavigator.goBack()),
      ),
    };
    for (final MapEntry(key: name, value: (closes, leave)) in ways.entries) {
      testWidgets('$name asks the page once: a no keeps the panel and the '
          'page, a yes lets go', (tester) async {
        final route = await open(tester);
        final asks = _Asks(() => false);
        openFrom(tester, 'one', _Page('below', asks: asks));
        await tester.pumpAndSettle();
        // Where a hand that picks a row has them.
        if (name == 'an arrow') {
          await tester.tap(id('row-other'));
          await tester.pumpAndSettle(const Duration(seconds: 1));
          await press(tester, LogicalKeyboardKey.arrowUp);
          asks.reasons.clear();
        }

        await leave(tester, route);
        await tester.pumpAndSettle(const Duration(seconds: 1));
        expect(asks.reasons, hasLength(1));
        expect(panel(), findsOneWidget);
        expect(find.text('page below'), findsOneWidget);
        expect(route.isCurrent, isTrue);

        asks.answer = () => true;
        await leave(tester, route);
        await tester.pumpAndSettle();
        expect(asks.reasons, hasLength(2));
        expect(find.text('page below', skipOffstage: false), findsNothing);
        expect(panel(), closes ? findsNothing : findsOneWidget);
      });
    }

    testWidgets('closing asks every page, and one no keeps them all', (
      tester,
    ) async {
      final under = _Asks(() => false);
      final route = await open(tester, first: _Page('one', asks: under));
      final over = _Asks(() => true);
      openFrom(tester, 'one', _Page('below', asks: over));
      await tester.pumpAndSettle();

      await tester.tap(close);
      await tester.pumpAndSettle();
      expect(over.reasons, [LeaveReason.closed]);
      expect(under.reasons, [LeaveReason.closed]);
      expect(pagesOf(route), ['calendarSettings', 'reportSettings']);
      expect(panel(), findsOneWidget);

      under.answer = () => true;
      await tester.tap(close);
      await tester.pumpAndSettle();
      expect(panel(), findsNothing);
    });

    testWidgets('the newest of two ways counts, asked for while the page is '
        'being asked', (tester) async {
      final answer = Completer<bool>();
      final asks = _Asks(() => answer.future);
      final route = await open(tester, first: _Page('one', asks: asks));

      await tester.tap(close);
      await tester.pump(const Duration(seconds: 1));
      await tester.tap(id('row-two'));
      await tester.pump(const Duration(seconds: 1));
      answer.complete(true);
      await tester.pumpAndSettle();
      expect(asks.reasons, hasLength(1));
      expect(pagesOf(route), ['fastingSettings']);
      expect(panel(), findsOneWidget);
    });
  });

  group('a page that holds the panel', () {
    testWidgets('keeps every way out shut and the ✕ off; the controller tells '
        'who listens that it is held, and when it is no more', (tester) async {
      final held = ValueNotifier(false);
      addTearDown(held.dispose);
      final route = await open(
        tester,
        first: ValueListenableBuilder(
          valueListenable: held,
          builder: (_, isHeld, child) =>
              PaneHold(isHeld: isHeld, child: child!),
          child: const _Page('one'),
        ),
      );
      final heard = <bool>[];
      route.pages.isHeld.addListener(() => heard.add(route.pages.isHeld.value));
      VoidCallback? onClose() => tester
          .widget<IconButton>(
            find.ancestor(of: close, matching: find.byType(IconButton)),
          )
          .onPressed;
      expect(onClose(), isNotNull);

      held.value = true;
      await tester.pumpAndSettle();
      expect(heard, [true]);
      expect(onClose(), isNull);
      await press(tester, LogicalKeyboardKey.escape);
      await tester.tapAt(const Offset(100, 700));
      await tester.pumpAndSettle(const Duration(seconds: 1));
      await tester.tap(id('row-two'));
      await tester.pumpAndSettle(const Duration(seconds: 1));
      expect(pagesOf(route), ['calendarSettings']);
      expect(panel(), findsOneWidget);

      held.value = false;
      await tester.pumpAndSettle();
      expect(heard, [true, false]);
      await tester.tap(close);
      await tester.pumpAndSettle();
      expect(panel(), findsNothing);
    });

    testWidgets('gives the ✕ back where it goes while it holds', (
      tester,
    ) async {
      final isThere = ValueNotifier(true);
      addTearDown(isThere.dispose);
      final route = await open(
        tester,
        first: ValueListenableBuilder(
          valueListenable: isThere,
          builder: (_, isThere, child) => isThere
              ? PaneHold(isHeld: true, child: child!)
              : const _Page('after it'),
          child: const _Page('one'),
        ),
      );
      expect(route.pages.isHeld.value, isTrue);

      isThere.value = false;
      await tester.pumpAndSettle();
      expect(route.pages.isHeld.value, isFalse);
      await tester.tap(close);
      await tester.pumpAndSettle();
      expect(panel(), findsNothing);
    });

    test('two holds end with the later one, each counted once', () {
      final pages = ShellController.panel(
        road: const [(page: SizedBox(), destination: _one)],
        places: settingsPlaces,
      );
      addTearDown(pages.dispose);
      final first = pages.hold();
      final second = pages.hold();
      first();
      first();
      expect(pages.isHeld.value, isTrue);
      second();
      expect(pages.isHeld.value, isFalse);
    });
  });

  group('what is beneath', () {
    testWidgets('has the keys again as the panel closes, where they were', (
      tester,
    ) async {
      await shell.pump(tester);
      final field = find.byKey(const ValueKey('field root'));
      await tester.tap(field);
      await tester.pumpAndSettle();
      bool hasKeys() => tester
          .state<EditableTextState>(
            find.descendant(of: field, matching: find.byType(EditableText)),
          )
          .widget
          .focusNode
          .hasFocus;
      expect(hasKeys(), isTrue);

      unawaited(shell.open(_one, page: const _Page('one')));
      await tester.pumpAndSettle();
      expect(hasKeys(), isFalse);
      await tester.tap(id(SemanticsIds.settingsHubRow('calendarSettings')));
      await tester.pumpAndSettle(const Duration(seconds: 1));
      await tester.tap(close);
      await tester.pumpAndSettle();
      expect(hasKeys(), isTrue);
    });

    testWidgets('is all that the next launch finds', (tester) async {
      await shell.pump(tester);
      unawaited(shell.open(allNotesPlace));
      await tester.pumpAndSettle();
      expect(shell.history.stack, [allNotesPlace]);

      unawaited(shell.open(_one, page: const _Page('one')));
      await tester.pumpAndSettle();
      expect(shell.history.stack, [allNotesPlace]);
      openFrom(tester, 'one', const _Page('below'));
      await tester.pumpAndSettle();
      expect(find.text('page below'), findsOneWidget);
      expect(shell.history.stack, [allNotesPlace]);
    });

    testWidgets('a page of the window hears that the panel came and went; one '
        'in the pane of a page over it, and of a sheet nothing', (
      tester,
    ) async {
      final log = <String>[];
      shell = ShellHarness(root: _Page('root', log: log));
      await open(tester, first: _Page('one', log: log));
      expect(log, ['root push', 'root covered', 'one push']);
      log.clear();

      openFrom(tester, 'one', _Page('below', log: log));
      await tester.pumpAndSettle();
      expect(log, ['one covered', 'below push']);
      log.clear();

      unawaited(
        showDialog<void>(
          context: at(tester, 'below'),
          builder: (_) => const AlertDialog(content: Text('sheet')),
        ),
      );
      await tester.pumpAndSettle();
      await press(tester, LogicalKeyboardKey.escape);
      expect(log, isEmpty);

      await tester.tap(id(SemanticsIds.settingsPaneBack));
      await tester.pumpAndSettle();
      expect(log, ['below left', 'one shown']);
      log.clear();

      await tester.tap(close);
      await tester.pump();
      expect(log, unorderedEquals(['one left', 'root shown']));
      await tester.pumpAndSettle();
      expect(log, hasLength(2));
    });

    testWidgets('a page over the panel covers the one in the pane', (
      tester,
    ) async {
      final log = <String>[];
      await open(tester, first: _Page('one', log: log));
      unawaited(shell.open(overWindowPlace));
      await tester.pumpAndSettle();
      shell.navigator.pop();
      await tester.pumpAndSettle();
      expect(log, ['one push', 'one covered', 'one shown']);
    });

    testWidgets('a quick second click outside, or on ✕, presses nothing under '
        'the panel', (tester) async {
      for (final inside in [false, true]) {
        // Under the ✕ lies the page of the window, and outside the sidebar.
        var presses = 0;
        shell = ShellHarness(
          root: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () => presses++,
            child: const SizedBox.expand(),
          ),
        );
        await open(tester);
        final closing = inside
            ? tester.getCenter(close)
            : tester.getCenter(id(SemanticsIds.sidebarCalendar));
        final before = shell.controller.revision;
        await tester.tapAt(closing, kind: PointerDeviceKind.mouse);
        await tester.pump(const Duration(milliseconds: 250));
        await tester.pump();
        await tester.tapAt(closing, kind: PointerDeviceKind.mouse);
        await tester.pumpAndSettle();
        expect(panel(), findsNothing);
        expect(shell.controller.revision, before);
        expect(presses, 0);

        // One that is no second click is heard there.
        if (inside) {
          await tester.pump(const Duration(seconds: 1));
          await tester.tapAt(closing, kind: PointerDeviceKind.mouse);
          expect(presses, 1);
        }
        await tester.pumpWidget(const SizedBox.shrink());
      }
    });
  });

  group('the header of the pane', () {
    testWidgets('a page of the column has the name of its row, and one over it '
        'the way back with that, and its own title', (tester) async {
      await open(tester);
      expect(find.text('Title one'), findsNothing);
      final name = find.descendant(
        of: find.byType(PaneHeader),
        matching: find.text('Row one'),
      );
      expect(name, findsOneWidget);
      final bar = tester.getRect(find.byType(PaneHeader));
      expect(bar.height, ShellMetrics.paneHeaderHeight);
      expect(tester.getRect(name).left - bar.left, ShellMetrics.paneTitleInset);
      expect(find.byType(BackButton), findsNothing);

      openFrom(
        tester,
        'one',
        _Page(
          'below',
          action: IconButton(
            onPressed: () {},
            icon: const Icon(Icons.add_rounded),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(
        find.descendant(
          of: id(SemanticsIds.settingsPaneBack),
          matching: find.text('Row one'),
        ),
        findsOneWidget,
      );
      expect(find.text('Title below'), findsOneWidget);
      expect(
        tester.getSize(find.widgetWithIcon(IconButton, Icons.add_rounded)),
        const Size(28, 28),
      );
      expect(
        tester.getRect(find.byType(PaneHeader)).right -
            tester
                .getRect(find.widgetWithIcon(IconButton, Icons.add_rounded))
                .right,
        ShellMetrics.paneHeaderEnd,
      );
    });
  });

  testWidgets('Settings opens at General, after that at the section left last, '
      'and its column has the rows of the hub', (tester) async {
    await shell.pump(tester, locale: const Locale('de'));
    SettingsPanelRoute panelOf(Future<void> opened) {
      unawaited(opened);
      return shell.routes.pushed.last as SettingsPanelRoute;
    }

    final first = panelOf(AppNavigator.toSettingsHub(at(tester, 'root')));
    expect(pagesOf(first), ['settings']);
    expect(
      [
        for (final group in first.groups(AppLocalizationsDe()))
          for (final row in group.rows) row.identifier,
      ],
      [
        SemanticsIds.settingsHubRow('calendarSettings'),
        SemanticsIds.settingsHubRow('calendarAppearance'),
        SemanticsIds.settingsHubRow('fastingSettings'),
        SemanticsIds.settingsHubRow('alertSettings'),
        SemanticsIds.settingsHubRow('markdownSettings'),
        SemanticsIds.settingsHubRow('settings'),
        SemanticsIds.settingsHubRow('language'),
        SemanticsIds.settingsAppearance,
        SemanticsIds.settingsHubRow('databaseSettings'),
        SemanticsIds.settingsHubRow('syncSettings'),
      ],
    );
    first.pages.place<void>(null, const _Page('two'), _two, null);
    await tester.pumpAndSettle();
    // Asked for with one open, it stays as it is.
    unawaited(AppNavigator.toSettingsHub(at(tester, 'two')));
    expect(pagesOf(first), ['fastingSettings']);
    first.close();
    await tester.pumpAndSettle();

    final again = panelOf(AppNavigator.toSettingsHub(at(tester, 'root')));
    expect(pagesOf(again), ['fastingSettings']);
    await tester.pumpWidget(const SizedBox.shrink());
  });
}
