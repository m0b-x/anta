import 'dart:async';

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:anta/constants/app_bar_metrics.dart';
import 'package:anta/constants/semantics_ids.dart';
import 'package:anta/constants/shell_metrics.dart';
import 'package:anta/controllers/in_place_search_controller.dart';
import 'package:anta/l10n/app_localizations.dart';
import 'package:anta/l10n/app_localizations_en.dart';
import 'package:anta/models/nav_destination.dart';
import 'package:anta/models/search_scope.dart';
import 'package:anta/services/app_navigator.dart';
import 'package:anta/services/mac_window.dart';
import 'package:anta/services/shell_controller.dart';
import 'package:anta/widgets/folder_sliver_app_bar.dart';
import 'package:anta/widgets/form_sheet_presenter.dart';
import 'package:anta/widgets/leading_nav_pair.dart';
import 'package:anta/widgets/search_field_app_bar.dart';
import 'package:anta/widgets/selection_app_bar.dart';
import 'package:anta/widgets/shell_back_button.dart';
import 'package:anta/widgets/toolbar_ends.dart';
import 'package:anta/widgets/unified_app_bars.dart';

import '../goldens/support/golden_fonts.dart';
import 'support/shell_harness.dart';

/// The bars of a page in a column of the Mac's shell: what they keep clear of
/// on the toolbar line, their way back, and that the phone's controls are not
/// there.
void main() {
  final l10n = AppLocalizationsEn();
  // Late: a finder by id wants the semantics a running test has.
  late final backId = find.bySemanticsIdentifier(SemanticsIds.shellDetailBack);

  setUpAll(loadGoldenFonts);

  late _Search search;
  late TextEditingController query;
  setUp(() {
    search = _Search();
    query = TextEditingController(text: 'squat');
  });
  tearDown(() {
    search.dispose();
    query.dispose();
  });

  Widget bar(PreferredSizeWidget bar) => Scaffold(appBar: bar);
  Widget sliver(Widget bar) => Scaffold(
    body: CustomScrollView(
      slivers: [
        bar,
        const SliverToBoxAdapter(child: SizedBox(height: 3000)),
      ],
    ),
  );
  const action = IconButton(icon: Icon(Icons.search), onPressed: null);

  /// Every bar of the app that a seated page may wear, with what it draws
  /// first and last on the toolbar line.
  final bars = <String, ({Widget page, Finder first, Finder last})>{
    'UnifiedAppBar': (
      page: bar(
        const UnifiedAppBar(title: Text('Title'), actions: [action, action]),
      ),
      first: find.text('Title'),
      last: find.byIcon(Icons.search).last,
    ),
    'NoteAppBar': (
      page: bar(const NoteAppBar(title: 'Title', actions: [action, action])),
      first: find.text('Title'),
      last: find.byIcon(Icons.search).last,
    ),
    'SettingsAppBar': (
      page: bar(
        const SettingsAppBar(title: 'Title', actions: [action, action]),
      ),
      first: find.text('Title'),
      last: find.byIcon(Icons.search).last,
    ),
    'SelectionAppBar': (
      page: bar(
        SelectionAppBar(
          count: 2,
          allSelected: false,
          onCancel: () {},
          onSelectAll: () {},
          onDeselectAll: () {},
        ),
      ),
      first: find.byIcon(Icons.close_rounded),
      last: find.byIcon(Icons.select_all_rounded),
    ),
    'SearchAppBar': (
      page: Builder(
        builder: (_) => bar(
          SearchAppBar(controller: query, hintText: 'Search', onClear: () {}),
        ),
      ),
      first: find.byType(TextField),
      last: find.byIcon(Icons.clear),
    ),
    'SearchFieldAppBar': (
      page: Builder(
        builder: (_) => sliver(
          SearchFieldAppBar(
            search: search,
            hintText: 'Search',
            selectedScope: const SearchScope.everywhere(),
            onLeave: () {},
          ),
        ),
      ),
      first: find.byType(BackButtonIcon),
      last: find.byType(TextField),
    ),
    'a raw bar in the wrapper': (
      page: bar(
        ToolbarEndsBar(
          child: AppBar(
            title: const Text('Title'),
            actions: const [action, action],
          ),
        ),
      ),
      first: find.text('Title'),
      last: find.byIcon(Icons.search).last,
    ),
  };

  Future<void> pumpEnds(
    WidgetTester tester,
    Widget page, {
    double? leading,
    double trailing = 0,
  }) => tester.pumpWidget(
    MaterialApp(
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: leading == null
          ? page
          : ToolbarEnds(leading: leading, trailing: trailing, child: page),
    ),
  );

  group('the toolbar line', () {
    for (final MapEntry(key: name, value: (:page, :first, :last))
        in bars.entries) {
      testWidgets('$name keeps its content inside both ends, its ground from '
          'edge to edge, and what is in it as it moves', (tester) async {
        await pumpEnds(tester, page);
        final (left, right) = (
          tester.getRect(first).left,
          tester.getRect(last).right,
        );
        await pumpEnds(tester, page, leading: 0);
        expect(tester.getRect(first).left, left);
        expect(tester.getRect(last).right, right);
        final kept = tester.element(first);

        await pumpEnds(tester, page, leading: 127, trailing: 60);
        expect(tester.getRect(first).left, left + 127);
        expect(tester.getRect(last).right, right - 60);
        expect(tester.element(first), same(kept));
        expect(tester.getRect(find.byType(AppBar)).left, 0);
        expect(tester.getRect(find.byType(AppBar)).right, 800);
      });
    }

    testWidgets("the folder bar's toolbar does; its large title stands below "
        'the line and stays', (tester) async {
      final page = sliver(
        const FolderSliverAppBar(
          title: 'Title',
          isRootPage: true,
          actions: [action],
        ),
      );
      await pumpEnds(tester, page, leading: 0);
      final title = find.byWidgetPredicate(
        (widget) =>
            widget is Text &&
            widget.style?.fontSize == AppBarMetrics.largeTitleFontSize,
      );
      final large = tester.getRect(title);
      final menu = tester.getRect(find.byIcon(Icons.menu_rounded));
      expect(large.top, greaterThan(AppBarMetrics.toolbarHeight));

      await pumpEnds(tester, page, leading: 127, trailing: 60);
      expect(tester.getRect(title), large);
      expect(
        tester.getRect(find.byIcon(Icons.menu_rounded)).left,
        menu.left + 127,
      );
      expect(tester.getRect(find.byIcon(Icons.search)).right, lessThan(740));
    });

    group('out of the columns', () {
      const channel = MethodChannel(MacWindow.channelName);
      final messenger =
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

      Future<void> buttonsEndAt(double inset) =>
          messenger.handlePlatformMessage(
            MacWindow.channelName,
            channel.codec.encodeMethodCall(
              MethodCall(MacWindow.leadingInsetChangedMethod, inset),
            ),
            (_) {},
          );

      setUp(() async {
        messenger.setMockMethodCallHandler(channel, (_) async => null);
        await MacWindow.instance.attach(onClose: () async {});
        await buttonsEndAt(79);
      });
      tearDown(() async {
        await buttonsEndAt(0);
        messenger.setMockMethodCallHandler(channel, null);
        channel.setMethodCallHandler(null);
      });

      final page = bar(const SettingsAppBar(title: 'Over', actions: [action]));
      ({double leading, double trailing}) ends(WidgetTester tester) =>
          ToolbarEnds.of(tester.element(find.text('Over')));

      testWidgets("a page over the window keeps clear of the window's buttons, "
          'and of nothing in full screen', (tester) async {
        final shell = ShellHarness();
        await shell.pump(tester);
        unawaited(shell.open(settingsPlace, page: page));
        await tester.pumpAndSettle();
        final back = find.byType(BackButton);
        final arrow = tester.element(back);
        final right = tester.getRect(find.byIcon(Icons.search)).right;
        expect(ends(tester), (leading: 91, trailing: 0));
        expect(tester.getRect(back).left, 91);

        await buttonsEndAt(0);
        await tester.pump();
        expect(ends(tester), (leading: 0, trailing: 0));
        expect(tester.getRect(back).left, 0);
        expect(tester.element(back), same(arrow));
        expect(tester.getRect(find.byIcon(Icons.search)).right, right);

        await buttonsEndAt(79);
        await tester.pump();
        expect(tester.getRect(back).left, 91);
      });

      testWidgets('a panel and a dialog keep clear of nothing', (tester) async {
        final shell = ShellHarness();
        await shell.pump(tester);
        final context = tester.element(find.text('page root'));
        for (final open in [
          () => showFormSheet<void>(
            context,
            kind: FormSheetKind.values.first,
            builder: (_) => page,
          ),
          () => showDialog<void>(context: context, builder: (_) => page),
        ]) {
          unawaited(open());
          await tester.pumpAndSettle();
          expect(ends(tester), (leading: 0, trailing: 0));
          shell.navigator.pop();
          await tester.pumpAndSettle();
        }
      });

      testWidgets('nor does any page on the phone', (tester) async {
        await tester.pumpWidget(
          MaterialApp(
            navigatorKey: AppNavigator.navigatorKey,
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: const StubPage('phone'),
          ),
        );
        unawaited(AppNavigator.rootPush<void>(page));
        await tester.pumpAndSettle();
        expect(ends(tester), (leading: 0, trailing: 0));
        expect(tester.getRect(find.byType(BackButton)).left, 0);
      });
    });
  });

  group('the way back', () {
    late ShellHarness shell;
    setUp(() => shell = ShellHarness());

    Widget settings(String title) => bar(SettingsAppBar(title: title));

    Finder inside(Finder what) =>
        find.descendant(of: find.byType(ShellBackButton), matching: what);

    String? hint(WidgetTester tester) =>
        tester.widget<Tooltip>(inside(find.byType(Tooltip))).message;

    bool isCut(WidgetTester tester, String text) => tester
        .renderObject<RenderParagraph>(
          find.descendant(of: find.text(text), matching: find.byType(RichText)),
        )
        .didExceedMaxLines;

    /// Twice the text size, in Roboto: the Mac's own face is not there in a
    /// test, and the boxes drawn for it are near twice as wide as letters.
    Widget doubled(BuildContext context, Widget? child) {
      final theme = Theme.of(context);
      return MediaQuery(
        data: MediaQuery.of(
          context,
        ).copyWith(textScaler: const TextScaler.linear(2)),
        child: Theme(
          data: theme.copyWith(
            textTheme: theme.textTheme.apply(fontFamily: 'Roboto'),
          ),
          child: child!,
        ),
      );
    }

    /// Rows and notes side by side, a page stacked over the rows, and the
    /// sidebar away: the narrowest bar there is, [inset] of it the window's
    /// buttons' and more Show Sidebar's.
    Future<void> coverTheList(
      WidgetTester tester, {
      required Widget over,
      double inset = 79,
    }) async {
      shell = ShellHarness(
        places: {
          NavDestinationKind.allNotes: (_) => PagePlace.sectionList,
          NavDestinationKind.note: (_) => PagePlace.detail,
        },
        isSidebarHidden: ValueNotifier(true),
      );
      final leadingInset = ValueNotifier(inset);
      addTearDown(leadingInset.dispose);
      await shell.pump(tester, leadingInset: leadingInset);
      unawaited(shell.open(allNotesPlace, page: settings(longTitle)));
      unawaited(shell.open(NavDestination.note(noteId: 'n1', folderId: 'f1')));
      shell.cover(over, from: ShellColumn.list);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    }

    testWidgets("is a chevron and the title of the page beneath, the bar's own "
        'title after it', (tester) async {
      await shell.pump(tester);
      unawaited(shell.open(alertsPlace, page: settings('Alerts')));
      await tester.pumpAndSettle();
      expect(find.byType(ShellBackButton), findsNothing);

      shell.cover(settings('Beneath nobody'));
      await tester.pumpAndSettle();
      final control = tester.getRect(backId);
      final column = tester.getRect(
        find.bySemanticsIdentifier(SemanticsIds.shellContent),
      );
      final glyph = tester.getRect(inside(find.byType(Icon)));
      final label = tester.getRect(inside(find.text('Alerts')));
      expect(control.left, column.left + ShellMetrics.backInset);
      expect(control.height, ShellMetrics.backHeight);
      expect(control.center.dy, AppBarMetrics.toolbarHeight / 2);
      expect(glyph.size, const Size.square(ShellMetrics.backGlyphSize));
      expect(glyph.left, control.left + 4);
      expect(label.left, glyph.right + ShellMetrics.backGap);
      // The room for the label is whole pixels.
      expect(control.right, closeTo(label.right + 8, 1));
      expect(
        tester.getRect(find.text('Beneath nobody')).left,
        closeTo(control.right + ShellMetrics.backTitleGap, 1),
      );
      final text = tester.widget<Text>(inside(find.text('Alerts')));
      expect(text.style!.fontSize, 13);
      expect(text.style!.fontWeight, FontWeight.w400);
      expect(
        text.style!.color,
        IconTheme.of(tester.element(inside(find.byType(Icon)))).color,
      );

      final said = tester.getSemantics(backId).getSemanticsData();
      expect(said.label, l10n.back);
      expect(said.value, 'Alerts');
      expect(said.flagsCollection.isButton, isTrue);
      expect(hint(tester), 'Alerts');
    });

    testWidgets('cuts a long title at 140, follows a new one, and is a chevron '
        'alone where the bar beneath says none', (tester) async {
      final title = ValueNotifier('Short');
      addTearDown(title.dispose);
      await shell.pump(tester);
      unawaited(
        shell.open(
          alertsPlace,
          page: ValueListenableBuilder(
            valueListenable: title,
            builder: (_, title, _) => settings(title),
          ),
        ),
      );
      shell.cover(settings('Over'));
      await tester.pumpAndSettle();
      expect(inside(find.text('Short')), findsOneWidget);

      title.value = longTitle;
      await tester.pumpAndSettle();
      expect(
        tester.getSize(inside(find.text(title.value))).width,
        ShellMetrics.backLabelMaxWidth,
      );
      expect(isCut(tester, longTitle), isTrue);
      expect(hint(tester), longTitle);
      expect(tester.getSemantics(backId).getSemanticsData().value, longTitle);
      expect(
        tester.getRect(find.text('Over')).left,
        tester.getRect(backId).right + ShellMetrics.backTitleGap,
      );

      unawaited(shell.open(calendarPlace));
      shell.cover(settings('Over'));
      await tester.pumpAndSettle();
      expect(inside(find.byType(Text)), findsNothing);
      expect(tester.getSize(backId).width, 4 + ShellMetrics.backGlyphSize + 8);
      expect(hint(tester), l10n.back);
      final said = tester.getSemantics(backId).getSemanticsData();
      expect(said.label, l10n.back);
      expect(said.value, isEmpty);
    });

    testWidgets("in the list's column with the sidebar away takes a third of "
        "the bar, and leaves the page's title and actions their own", (
      tester,
    ) async {
      await coverTheList(
        tester,
        over: bar(const SettingsAppBar(title: 'Over', actions: [action])),
      );
      final back = find.bySemanticsIdentifier(SemanticsIds.shellListBack);
      final list = tester.getRect(
        find.bySemanticsIdentifier(SemanticsIds.shellList),
      );
      final ends = ToolbarEnds.of(tester.element(find.text('Over')));
      final room = list.width - ends.leading - ends.trailing;
      expect(room, lessThan(ShellMetrics.listWidth - 79));
      final control = tester.getRect(back);
      final title = tester.getRect(find.text('Over'));
      final button = tester.getRect(
        find.widgetWithIcon(IconButton, Icons.search),
      );
      expect(
        tester.getSize(inside(find.text(longTitle))).width,
        (room / 3).floorToDouble(),
      );
      expect(control.left, list.left + ends.leading + ShellMetrics.backInset);
      expect(title.left, control.right + ShellMetrics.backTitleGap);
      expect(title.width, greaterThan(0));
      expect(title.right, lessThanOrEqualTo(button.left));
      expect(button.right, lessThanOrEqualTo(list.right));
    });

    testWidgets('is the chevron alone where a third of the bar is too little '
        'to read, and still says where it leads', (tester) async {
      await coverTheList(
        tester,
        over: bar(const SettingsAppBar(title: 'Over')),
        inset: 140,
      );
      final back = find.bySemanticsIdentifier(SemanticsIds.shellListBack);
      expect(inside(find.byType(Text)), findsNothing);
      expect(tester.getSize(back).width, 4 + ShellMetrics.backGlyphSize + 8);
      expect(hint(tester), longTitle);
      final said = tester.getSemantics(back).getSemanticsData();
      expect(said.label, l10n.back);
      expect(said.value, longTitle);
    });

    testWidgets('goes back in its own column, by its own id', (tester) async {
      shell = ShellHarness(
        places: {
          NavDestinationKind.allNotes: (_) => PagePlace.sectionList,
          NavDestinationKind.note: (_) => PagePlace.detail,
        },
      );
      await shell.pump(tester);
      unawaited(shell.open(allNotesPlace));
      unawaited(shell.open(NavDestination.note(noteId: 'n1', folderId: 'f1')));
      shell
        ..cover(settings('List'), from: ShellColumn.list)
        ..cover(settings('Detail'), from: ShellColumn.detail);
      await tester.pumpAndSettle();

      await tester.tap(find.bySemanticsIdentifier(SemanticsIds.shellListBack));
      await tester.pumpAndSettle();
      expect(find.text('page allNotes'), findsOneWidget);
      expect(find.text('Detail'), findsOneWidget);
      await tester.tap(backId);
      await tester.pumpAndSettle();
      expect(find.text('page note'), findsOneWidget);
    });

    testWidgets("asks the page's PopScopes", (tester) async {
      var asked = 0;
      await shell.pump(tester);
      shell.cover(
        PopScope(
          canPop: false,
          onPopInvokedWithResult: (_, _) => asked++,
          child: settings('Held'),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(backId);
      await tester.pumpAndSettle();
      expect(asked, 1);
      expect(find.text('Held'), findsOneWidget);
    });

    testWidgets('comes to no first page while a dialog is over it, and goes '
        'when the page beneath leaves', (tester) async {
      shell = ShellHarness(
        places: {
          NavDestinationKind.allNotes: (_) => PagePlace.sectionList,
          NavDestinationKind.note: (_) => PagePlace.detail,
        },
      );
      final title = ValueNotifier('First');
      addTearDown(title.dispose);
      await shell.pump(tester);
      unawaited(
        shell.open(
          allNotesPlace,
          page: ValueListenableBuilder(
            valueListenable: title,
            builder: (_, title, _) => settings(title),
          ),
        ),
      );
      unawaited(
        showDialog<void>(
          context: shell.navigator.context,
          builder: (_) => const AlertDialog(content: Text('dialog')),
        ),
      );
      await tester.pumpAndSettle();
      title.value = 'Second';
      await tester.pumpAndSettle();
      expect(find.byType(ShellBackButton), findsNothing);
      shell.navigator.pop();
      await tester.pumpAndSettle();

      unawaited(shell.open(NavDestination.note(noteId: 'n1', folderId: 'f1')));
      final beneath = shell.controller.stackOf(ShellColumn.detail).single;
      shell.cover(settings('Over'), from: ShellColumn.detail);
      await tester.pumpAndSettle();
      expect(backId, findsOneWidget);
      ColumnSeat(shell.controller, ShellColumn.detail, beneath).leave();
      await tester.pumpAndSettle();
      expect(find.text('Over'), findsOneWidget);
      expect(backId, findsNothing);
    });

    for (final (name, page) in [
      ('UnifiedAppBar', bar(const UnifiedAppBar(title: Text('Title')))),
      ('NoteAppBar', bar(const NoteAppBar(title: 'Title'))),
      ('SettingsAppBar', bar(const SettingsAppBar(title: 'Title'))),
      (
        "the root's folder bar",
        sliver(const FolderSliverAppBar(title: 'Title', isRootPage: true)),
      ),
      (
        "a folder's bar",
        sliver(const FolderSliverAppBar(title: 'Title', isRootPage: false)),
      ),
    ]) {
      testWidgets('is the only control before the title of $name, and none is '
          'there on a first page', (tester) async {
        void expectNoPhoneControl() {
          expect(find.byIcon(Icons.menu_rounded), findsNothing);
          expect(find.byType(LeadingNavPair), findsNothing);
          expect(find.byType(BackButtonIcon), findsNothing);
        }

        await shell.pump(tester);
        unawaited(shell.open(alertsPlace, page: page));
        await tester.pumpAndSettle();
        expectNoPhoneControl();
        expect(find.byType(ShellBackButton), findsNothing);

        unawaited(shell.open(recentPlace, page: settings('Beneath')));
        shell.cover(KeyedSubtree(key: UniqueKey(), child: page));
        await tester.pumpAndSettle();
        expectNoPhoneControl();
        expect(inside(find.text('Beneath')), findsOneWidget);
        await tester.tap(backId);
        await tester.pumpAndSettle();
        expect(find.text('Beneath'), findsOneWidget);
      });
    }

    testWidgets('at twice the text size and in German neither title is cut', (
      tester,
    ) async {
      await shell.pump(
        tester,
        surface: const Size(700, 480),
        locale: const Locale('de'),
        builder: doubled,
      );
      unawaited(shell.open(alertsPlace, page: settings('Erinnerungen')));
      shell.cover(settings('Kalenderkategorien'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(isCut(tester, 'Erinnerungen'), isFalse);
      expect(isCut(tester, 'Kalenderkategorien'), isFalse);
      expect(
        tester.getSize(inside(find.text('Erinnerungen'))).width,
        greaterThan(ShellMetrics.backLabelMaxWidth),
        reason: 'the room grew with the text',
      );
      expect(
        tester.getSize(backId).height,
        lessThanOrEqualTo(AppBarMetrics.toolbarHeight),
      );
    });

    testWidgets('grows with the text, and yields to its bar before that', (
      tester,
    ) async {
      final leading = ValueNotifier(0.0);
      addTearDown(leading.dispose);
      await shell.pump(tester, builder: doubled, leadingInset: leading);
      unawaited(shell.open(alertsPlace, page: settings(longTitle)));
      shell.cover(settings('Over'));
      await tester.pumpAndSettle();
      double label() => tester.getSize(inside(find.text(longTitle))).width;
      expect(label(), 2 * ShellMetrics.backLabelMaxWidth);

      tester.view.physicalSize = const Size(700, 480);
      await tester.pumpAndSettle();
      final ends = ToolbarEnds.of(tester.element(find.text('Over')));
      expect(label(), ((700 - ends.leading) / 3).floorToDouble());
      expect(label(), lessThan(2 * ShellMetrics.backLabelMaxWidth));
      expect(tester.getSize(find.text('Over')).width, greaterThan(0));
    });
  });

  testWidgets('off the shell a settings bar keeps its arrow', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        navigatorKey: AppNavigator.navigatorKey,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: const SizedBox(),
      ),
    );
    unawaited(
      AppNavigator.rootPush<void>(
        const Scaffold(appBar: SettingsAppBar(title: 'Title')),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byType(BackButton), findsOneWidget);
    expect(find.byType(ShellBackButton), findsNothing);
  });
}

const NavDestination alertsPlace = NavDestination(NavDestinationKind.alerts);
const String longTitle = 'A name that is far too long for a way back to say';

/// The two things a search bar holds, with nothing that searches.
class _Search extends Fake implements InPlaceSearchController {
  @override
  final TextEditingController textController = TextEditingController();
  @override
  final FocusNode focusNode = FocusNode();

  @override
  void dispose() {
    textController.dispose();
    focusNode.dispose();
  }
}
