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
import 'package:anta/widgets/search_surface.dart';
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

    /// The text at [scale], in Roboto: the Mac's own face is not there in a
    /// test, and the boxes drawn for it are near twice as wide as letters.
    TransitionBuilder scaled(double scale) => (context, child) {
      final theme = Theme.of(context);
      return MediaQuery(
        data: MediaQuery.of(
          context,
        ).copyWith(textScaler: TextScaler.linear(scale)),
        child: Theme(
          data: theme.copyWith(
            textTheme: theme.textTheme.apply(fontFamily: 'Roboto'),
          ),
          child: child!,
        ),
      );
    };
    final doubled = scaled(2);

    /// Rows and notes side by side and a page stacked over the rows. With the
    /// sidebar away it is the narrowest bar there is, [inset] of it the
    /// window's buttons' and more Show Sidebar's.
    Future<void> coverTheList(
      WidgetTester tester, {
      required Widget over,
      String beneath = longTitle,
      double inset = 79,
      Size surface = const Size(1280, 800),
      bool isSidebarHidden = true,
      TransitionBuilder? builder,
    }) async {
      shell = ShellHarness(
        places: listAndDetail,
        isSidebarHidden: ValueNotifier(isSidebarHidden),
      );
      final leadingInset = ValueNotifier(inset);
      addTearDown(leadingInset.dispose);
      await shell.pump(
        tester,
        surface: surface,
        builder: builder,
        leadingInset: leadingInset,
      );
      unawaited(shell.open(allNotesPlace, page: settings(beneath)));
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

    // The sidebar is beside the columns at 1280 and folds at 700, where the
    // window's buttons and Show Sidebar take 127 of the list's 300.
    for (final surface in const [Size(700, 480), Size(1280, 800)]) {
      for (final beneath in ['Notes', longTitle]) {
        for (final scale in [1.0, 2.0]) {
          testWidgets("in the list's column of a ${surface.width.toInt()} wide "
              'window draws ${beneath == longTitle ? 'a long' : 'a short'} '
              'title only where the page has room for its own, at $scale', (
            tester,
          ) async {
            for (var count = 0; count <= 3; count++) {
              await coverTheList(
                tester,
                surface: surface,
                isSidebarHidden: false,
                builder: scaled(scale),
                beneath: beneath,
                over: bar(
                  SettingsAppBar(
                    title: ownTitle,
                    actions: [for (var i = 0; i < count; i++) action],
                  ),
                ),
              );
              final reason = '$count actions';
              final list = tester.getRect(
                find.bySemanticsIdentifier(SemanticsIds.shellList),
              );
              final title = tester.getRect(find.text(ownTitle));
              final room =
                  (count == 0
                      ? list.right - 8
                      : tester.getRect(find.byType(IconButton).first).left -
                            2) -
                  title.left;
              final label = inside(find.text(beneath));
              final isDrawn = label.evaluate().isNotEmpty;
              expect(
                isDrawn,
                surface.width == 1280 && (beneath != longTitle || count < 2),
                reason: reason,
              );
              if (isDrawn) {
                expect(
                  room,
                  greaterThanOrEqualTo(ShellMetrics.backTitleMinWidth),
                  reason: reason,
                );
                expect(
                  drawnSize(tester, label),
                  lessThan(drawnSize(tester, find.text(ownTitle))),
                  reason: reason,
                );
              }
              // Three actions beside the window's buttons are the worst.
              expect(room, greaterThanOrEqualTo(41), reason: reason);
              expect(title.width, greaterThan(room - 20), reason: reason);
              expect(hint(tester), beneath, reason: reason);
              await tester.pumpWidget(const SizedBox());
            }
          });
        }
      }
    }

    testWidgets("in the list's column takes a third of the bar, and leaves the "
        "page's title and actions their own", (tester) async {
      await coverTheList(
        tester,
        isSidebarHidden: false,
        over: bar(const SettingsAppBar(title: 'Over', actions: [action])),
      );
      final back = find.bySemanticsIdentifier(SemanticsIds.shellListBack);
      final list = tester.getRect(
        find.bySemanticsIdentifier(SemanticsIds.shellList),
      );
      final control = tester.getRect(back);
      final title = tester.getRect(find.text('Over'));
      final button = tester.getRect(
        find.widgetWithIcon(IconButton, Icons.search),
      );
      expect(
        tester.getSize(inside(find.text(longTitle))).width,
        ShellMetrics.listWidth / 3,
      );
      expect(control.left, list.left + ShellMetrics.backInset);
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
      expect(
        tester.getRect(back).left,
        ToolbarEnds.of(tester.element(find.text('Over'))).leading,
        reason: "past the bar's own inset, the reserved end is all there is",
      );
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
      unawaited(shell.open(alertsPlace));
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

        unawaited(shell.open(calendarPlace, page: settings('Beneath')));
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
        drawnSize(tester, inside(find.text('Erinnerungen'))),
        closeTo(
          ShellMetrics.backLabelSize * AppBarMetrics.titleMaxTextScale,
          0.01,
        ),
      );
      expect(
        tester.getSize(backId).height,
        lessThanOrEqualTo(AppBarMetrics.toolbarHeight),
      );
    });

    testWidgets("grows with the text as far as the bar's title does, and "
        'yields to its bar before that', (tester) async {
      final leading = ValueNotifier(0.0);
      addTearDown(leading.dispose);
      await shell.pump(tester, builder: doubled, leadingInset: leading);
      unawaited(shell.open(alertsPlace, page: settings(longTitle)));
      shell.cover(settings('Over'));
      await tester.pumpAndSettle();
      double label() => tester.getSize(inside(find.text(longTitle))).width;
      final most =
          (ShellMetrics.backLabelMaxWidth * AppBarMetrics.titleMaxTextScale)
              .floorToDouble();
      expect(label(), most);

      leading.value = 150;
      tester.view.physicalSize = const Size(700, 480);
      await tester.pumpAndSettle();
      final ends = ToolbarEnds.of(tester.element(find.text('Over')));
      expect(label(), ((700 - ends.leading) / 3).floorToDouble());
      expect(label(), lessThan(most));
      expect(tester.getSize(find.text('Over')).width, greaterThan(0));
    });

    testWidgets('leaves a search field its state as it goes', (tester) async {
      shell = ShellHarness(places: listAndDetail);
      await shell.pump(tester);
      unawaited(shell.open(allNotesPlace));
      unawaited(shell.open(NavDestination.note(noteId: 'n1', folderId: 'f1')));
      final beneath = shell.controller.stackOf(ShellColumn.detail).single;
      shell.cover(
        bar(SearchAppBar(controller: query, hintText: 'Search')),
        from: ShellColumn.detail,
      );
      await tester.pumpAndSettle();
      expect(backId, findsOneWidget);
      final field = tester.element(find.byType(TextField));
      ColumnSeat(shell.controller, ShellColumn.detail, beneath).leave();
      await tester.pumpAndSettle();
      expect(backId, findsNothing);
      expect(tester.element(find.byType(TextField)), same(field));
    });

    testWidgets("stays beside a folder bar's large title", (tester) async {
      await shell.pump(tester);
      unawaited(shell.open(alertsPlace, page: settings('Alerts')));
      shell.cover(
        sliver(const FolderSliverAppBar(title: 'Title', isRootPage: false)),
      );
      await tester.pumpAndSettle();
      Finder faded(Finder of) =>
          find.ancestor(of: of, matching: find.byType(AnimatedOpacity));
      final title = find.descendant(
        of: find.byType(NavigationToolbar),
        matching: find.text('Title'),
      );
      double opacity() =>
          tester.widget<AnimatedOpacity>(faded(title).first).opacity;
      expect(find.byType(ShellBackButton), findsOneWidget);
      expect(faded(find.byType(ShellBackButton)), findsNothing);
      expect(opacity(), 0);
      await tester.drag(find.byType(CustomScrollView), const Offset(0, -400));
      await tester.pumpAndSettle();
      expect(opacity(), 1);
      expect(
        tester.getRect(title).left,
        closeTo(tester.getRect(backId).right + ShellMetrics.backTitleGap, 1),
      );
    });
  });

  group("a column's toolbar", () {
    late ShellHarness shell;

    Finder column(String id) => find.bySemanticsIdentifier(id);

    Widget page(int count, {String title = 'Title'}) => bar(
      SettingsAppBar(
        title: title,
        actions: [for (var i = 0; i < count; i++) action],
      ),
    );

    /// The [finder]'s part of the page in the column [id].
    Finder within(String id, Finder finder) =>
        find.descendant(of: column(id), matching: finder);

    /// That the bar of the page in [id] starts its title at [start] and ends
    /// its last action at [end], from the column's edges, with [gap] between
    /// two actions.
    void expectToolbar(
      WidgetTester tester,
      String id, {
      required int count,
      required double start,
      required double end,
      required double gap,
    }) {
      final reason = '$count actions in $id';
      final edges = tester.getRect(column(id));
      final title = tester.getRect(within(id, find.text('Title')));
      final buttons = within(id, find.byType(IconButton));
      expect(buttons, findsNWidgets(count), reason: reason);
      final rects = [
        for (var i = 0; i < count; i++) tester.getRect(buttons.at(i)),
      ];
      expect(title.left - edges.left, start, reason: reason);
      if (rects.isNotEmpty) {
        expect(edges.right - rects.last.right, end, reason: reason);
      }
      for (var i = 1; i < count; i++) {
        expect(rects[i].left - rects[i - 1].right, gap, reason: reason);
      }
    }

    // At 700 the leading column's bar starts where the window's buttons and
    // Show Sidebar end: 79 and 48.
    for (final (surface, leading) in const [
      (Size(1280, 800), null),
      (Size(700, 480), 127.0),
    ]) {
      final width = surface.width.toInt();
      testWidgets('of a $width wide window starts the title and sets the '
          'actions as its column has them, however many', (tester) async {
        final inset = ValueNotifier(79.0);
        addTearDown(inset.dispose);
        for (final count in [0, 1, 3]) {
          shell = ShellHarness(places: listAndDetail);
          await shell.pump(tester, surface: surface, leadingInset: inset);
          unawaited(shell.open(alertsPlace, page: page(count)));
          await tester.pumpAndSettle();
          expectToolbar(
            tester,
            SemanticsIds.shellContent,
            count: count,
            start: leading ?? 22,
            end: 12,
            gap: 4,
          );

          unawaited(shell.open(allNotesPlace, page: page(count)));
          unawaited(
            shell.open(
              NavDestination.note(noteId: 'n1', folderId: 'f1'),
              page: page(count),
            ),
          );
          await tester.pumpAndSettle();
          expectToolbar(
            tester,
            SemanticsIds.shellList,
            count: count,
            start: leading ?? 18,
            end: 8,
            gap: 2,
          );
          expectToolbar(
            tester,
            SemanticsIds.shellDetail,
            count: count,
            start: 22,
            end: 12,
            gap: 4,
          );
          await tester.pumpWidget(const SizedBox());
        }
      });
    }

    for (final (name, page) in [
      (
        'UnifiedAppBar',
        bar(const UnifiedAppBar(title: Text('Title'), actions: [action])),
      ),
      ('NoteAppBar', bar(const NoteAppBar(title: 'Title', actions: [action]))),
      (
        "the folder's collapsed bar",
        sliver(
          const FolderSliverAppBar(
            title: 'Title',
            isRootPage: true,
            actions: [action],
          ),
        ),
      ),
      (
        'a raw bar in the wrapper',
        bar(
          ToolbarEndsBar(
            child: AppBar(title: const Text('Title'), actions: const [action]),
          ),
        ),
      ),
    ]) {
      testWidgets('is the same in $name', (tester) async {
        shell = ShellHarness();
        await shell.pump(tester);
        unawaited(shell.open(alertsPlace, page: page));
        await tester.pumpAndSettle();
        final edges = tester.getRect(column(SemanticsIds.shellContent));
        final title = find.descendant(
          of: find.byType(NavigationToolbar),
          matching: find.text('Title'),
        );
        expect(tester.getRect(title).left, edges.left + 22);
        expect(
          tester
              .getRect(
                within(SemanticsIds.shellContent, find.byType(IconButton)),
              )
              .right,
          edges.right - 12,
        );
      });
    }

    testWidgets("starts a selection's count after its own ✕", (tester) async {
      shell = ShellHarness();
      await shell.pump(tester);
      unawaited(shell.open(alertsPlace, page: bars['SelectionAppBar']!.page));
      await tester.pumpAndSettle();
      final close = find.widgetWithIcon(IconButton, Icons.close_rounded);
      final count = tester.getRect(find.text('2'));
      expect(count.left, greaterThan(tester.getRect(close).right));
      expect(count.left, lessThan(tester.getRect(close).right + 24));
    });

    testWidgets("draws the actions and the way back in Show Sidebar's colour, "
        'and the title in its own', (tester) async {
      shell = ShellHarness();
      await shell.pump(tester);
      const search = IconButton(icon: Icon(Icons.search), onPressed: _nothing);
      unawaited(shell.open(alertsPlace, page: page(0, title: 'Beneath')));
      shell.cover(bar(const SettingsAppBar(title: 'Title', actions: [search])));
      await tester.pumpAndSettle();
      final colors = Theme.of(tester.element(find.text('Title'))).colorScheme;
      Color? drawn(Finder of) => tester
          .renderObject<RenderParagraph>(
            find.descendant(of: of, matching: find.byType(RichText)).first,
          )
          .text
          .style
          ?.color;
      expect(drawn(find.byIcon(Icons.search)), colors.onSurfaceVariant);
      expect(
        drawn(find.byIcon(Icons.chevron_left_rounded)),
        colors.onSurfaceVariant,
      );
      expect(drawn(find.text('Beneath')), colors.onSurfaceVariant);
      expect(drawn(find.text('Title')), colors.onSurface);
      expect(
        tester.getSize(find.byIcon(Icons.search)),
        Size.square(AppBarMetrics.glyphSize),
      );
    });

    testWidgets("draws the glyphs of a page's own bar in that colour too, "
        'where the page leaves them to it', (tester) async {
      shell = ShellHarness();
      await shell.pump(tester);
      unawaited(shell.open(alertsPlace, page: const _OwnBarPage()));
      await tester.pumpAndSettle();
      final colors = Theme.of(tester.element(find.text('Own'))).colorScheme;
      expect(glyphColour(tester, Icons.search), colors.onSurfaceVariant);
      expect(
        tester.getSize(find.byIcon(Icons.search)),
        Size.square(AppBarMetrics.glyphSize),
      );
    });
  });

  group('the text zoom', () {
    Widget doubled(BuildContext context, Widget? child) => MediaQuery(
      data: MediaQuery.of(
        context,
      ).copyWith(textScaler: const TextScaler.linear(2)),
      child: child!,
    );
    const ten = TextStyle(fontSize: 10);
    // An action's: an `AppBar` clamps no more than its title.
    const page = Scaffold(
      appBar: SettingsAppBar(
        title: 'Title',
        actions: [Text('Action', style: ten)],
      ),
      body: Text('Body', style: ten),
    );

    testWidgets('of a seated bar ends at 1.34 in all of it, and the page under '
        'it has the whole', (tester) async {
      final shell = ShellHarness();
      await shell.pump(tester, builder: doubled);
      unawaited(shell.open(alertsPlace, page: page));
      await tester.pumpAndSettle();
      expect(
        drawnSize(tester, find.text('Title')),
        closeTo(AppBarMetrics.titleFontSize * 1.34, 0.01),
      );
      expect(drawnSize(tester, find.text('Action')), closeTo(13.4, 0.01));
      expect(drawnSize(tester, find.text('Body')), 20);
    });

    testWidgets('of a bar on the phone ends nowhere but in its title', (
      tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          builder: doubled,
          home: page,
        ),
      );
      expect(drawnSize(tester, find.text('Action')), 20);
    });

    testWidgets('of the chips under a seated search field is the page\'s', (
      tester,
    ) async {
      final shell = ShellHarness();
      await shell.pump(tester, builder: doubled);
      unawaited(
        shell.open(
          alertsPlace,
          page: Builder(
            builder: (_) => sliver(
              SearchFieldAppBar(
                search: search,
                hintText: 'Search',
                selectedScope: const SearchScope.everywhere(),
                folderScope: const FolderScope(folderId: 'f', name: 'Chip'),
                onLeave: () {},
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final chip = tester.renderObject<RenderParagraph>(
        find.descendant(of: find.text('Chip'), matching: find.byType(RichText)),
      );
      expect(chip.textScaler.scale(10), 20);
      expect(drawnSize(tester, find.text('Search')), lessThan(15 * 1.35));
    });

    testWidgets('of the chips on the phone is the bar\'s, with nothing around '
        'them that follows the keyboard', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: sliver(
            SearchFieldAppBar(
              search: search,
              hintText: 'Search',
              selectedScope: const SearchScope.everywhere(),
              folderScope: const FolderScope(folderId: 'f', name: 'Chip'),
              onLeave: () {},
            ),
          ),
        ),
      );
      InheritedElement? media(Finder finder) => tester
          .element(finder)
          .getElementForInheritedWidgetOfExactType<MediaQuery>();
      expect(
        media(find.byType(SearchScopeChips)),
        same(media(find.byType(BackButtonIcon))),
      );
    });
  });

  testWidgets("on the phone a page's own bar draws its glyphs as it did", (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: const _OwnBarPage(),
      ),
    );
    final colors = Theme.of(tester.element(find.text('Own'))).colorScheme;
    expect(glyphColour(tester, Icons.search), colors.onSurface);
    expect(
      tester.getSize(find.byIcon(Icons.search)),
      Size.square(AppBarMetrics.glyphSize),
    );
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
const String ownTitle = 'A page whose own name is longer than its whole column';

/// Rows and notes side by side.
final Map<Enum, PlaceRule> listAndDetail = {
  NavDestinationKind.allNotes: (_) => PagePlace.sectionList,
  NavDestinationKind.note: (_) => PagePlace.detail,
};

void _nothing() {}

/// A page with a bar of its own, as the calendar's four pages have: it takes
/// its glyphs from [ToolbarEndsBar.glyphs].
class _OwnBarPage extends StatelessWidget {
  const _OwnBarPage();

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: ToolbarEndsBar(
      child: AppBar(
        title: const Text('Own'),
        iconTheme: ToolbarEndsBar.glyphs(context),
        actionsIconTheme: ToolbarEndsBar.glyphs(context),
        actions: const [
          IconButton(icon: Icon(Icons.search), onPressed: _nothing),
        ],
      ),
    ),
  );
}

/// The colour the glyph [icon] is drawn in.
Color? glyphColour(WidgetTester tester, IconData icon) => tester
    .renderObject<RenderParagraph>(
      find
          .descendant(of: find.byIcon(icon), matching: find.byType(RichText))
          .first,
    )
    .text
    .style
    ?.color;

/// How large the text [finder] finds is drawn, its scale included.
double drawnSize(WidgetTester tester, Finder finder) {
  final text = tester.renderObject<RenderParagraph>(
    find.descendant(of: finder, matching: find.byType(RichText)),
  );
  return text.textScaler.scale(text.text.style!.fontSize!);
}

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
