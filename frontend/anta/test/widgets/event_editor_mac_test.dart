import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:re_editor/re_editor.dart';

import 'package:anta/bloc/markdown_bar/markdown_bar_bloc.dart';
import 'package:anta/constants/app_theme.dart';
import 'package:anta/constants/markdown_bar_metrics.dart';
import 'package:anta/constants/semantics_ids.dart';
import 'package:anta/constants/shell_metrics.dart';
import 'package:anta/database/database.dart';
import 'package:anta/l10n/app_localizations.dart';
import 'package:anta/models/calendar_event.dart';
import 'package:anta/models/nav_destination.dart';
import 'package:anta/models/recurrence_rule.dart';
import 'package:anta/services/markdown_bar_service.dart';
import 'package:anta/services/settings_service.dart';
import 'package:anta/services/share_service.dart';
import 'package:anta/widgets/event_description_sheet.dart';
import 'package:anta/widgets/event_editor_sheet.dart';
import 'package:anta/widgets/event_template_editor_sheet.dart';
import 'package:anta/widgets/form_rows.dart';
import 'package:anta/widgets/markdown_bar.dart';
import 'package:anta/widgets/modern_editor_wrapper.dart';

import '../database/support/db_test_support.dart';
import '../goldens/support/golden_fonts.dart';
import '../support/mac_layout_variant.dart';
import 'support/layout_errors.dart';
import 'support/painted_color.dart';

/// The event form on the Mac (`docs/macos-calendar-forms.md`, slice 6): as tall
/// as its rows, its description's formatting bar in the top line, and a form
/// that follows the caret and nothing more. In the phone's own font, which
/// stands in for the system's.
///
/// **Platform trap.** The fork resolves its platform flags once per test
/// process, so they are read under the macOS override before any editor is
/// built, and the phone's cases stay in `event_editor_sheet_description_test`;
/// the two here say that a rule of the Mac's leaves, or cures, the phone.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const mac = MacLayoutVariant();
  const smallest = MacLayoutVariant(
    surface: Size(ShellMetrics.windowMinWidth, ShellMetrics.windowMinHeight),
  );

  late AppDatabase db;
  late MarkdownBarBloc bar;
  late MarkdownBarBloc loadedBar;
  late _ReadingBar reading;

  setUpAll(() async {
    debugDefaultTargetPlatformOverride = TargetPlatform.macOS;
    expect(kIsMacOS, isTrue);
    debugDefaultTargetPlatformOverride = null;
    await loadGoldenFonts();
    await loadMacFontStandIn();
  });

  setUp(() async {
    SettingsService.reset();
    db = await openTestDatabase();
    SettingsService.forTesting(db);
    final service = await MarkdownBarService.forTesting(db);
    bar = loadedBar = MarkdownBarBloc(barService: service)
      ..add(const LoadMarkdownBar());
    await bar.stream.firstWhere((state) => state is MarkdownBarLoaded);
    reading = _ReadingBar(service);
  });

  tearDown(() async {
    await loadedBar.close();
    await reading.close();
    MarkdownBarService.reset();
    SettingsService.reset();
    await db.close();
  });

  Finder byId(String id) => find.byWidgetPredicate(
    (widget) => widget is Semantics && widget.properties.identifier == id,
  );
  final panel = byId(SemanticsIds.panel);
  final question = find.text('Unsaved changes');
  final header = find.byType(FormSheetHeader);
  final editor = find.byType(CodeEditor);
  final formattingBar = find.byType(MarkdownBar);
  final form = find.descendant(
    of: byId(SemanticsIds.eventForm),
    matching: find.byType(SingleChildScrollView),
  );

  Future<void> click(WidgetTester tester, Finder target) async {
    await tester.tap(target, kind: PointerDeviceKind.mouse);
    await tester.pumpAndSettle();
  }

  Future<void> openApp(
    WidgetTester tester,
    Future<Object?> Function(BuildContext context) show, {
    Locale locale = const Locale('en'),
    double zoom = 1,
    bool isDark = false,
    bool isPhone = false,
    List<NavigatorObserver> observers = const [],
  }) async {
    if (isPhone) {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(412, 915);
      addTearDown(tester.view.reset);
    }
    await tester.pumpWidget(
      BlocProvider<MarkdownBarBloc>.value(
        value: bar,
        child: MaterialApp(
          theme: isDark ? AppTheme.dark() : AppTheme.light(),
          locale: locale,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          navigatorObservers: observers,
          builder: (context, child) => MediaQuery.withClampedTextScaling(
            minScaleFactor: zoom,
            maxScaleFactor: zoom,
            child: child!,
          ),
          home: Scaffold(
            body: Builder(
              builder: (context) => TextButton(
                onPressed: () => show(context),
                child: const Text('open'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    expect(panel, isPhone ? findsNothing : findsOneWidget);
  }

  Future<void> openForm(
    WidgetTester tester, {
    String? description,
    String title = 'Leg day',
    Locale locale = const Locale('en'),
    double zoom = 1,
    bool isDark = false,
    bool isPhone = false,
    ShareAvailability share = const ShareNotPaired(),
    List<NavigatorObserver> observers = const [],
  }) => openApp(
    tester,
    (context) => EventEditorSheet.show(
      context,
      defaultDate: DateTime.utc(2026, 8, 20),
      shareAvailability: share,
      initialEvent: description == null
          ? null
          : CalendarEvent(
              id: 'leg-day',
              title: title,
              categoryId: 'gym',
              description: description,
              startDate: DateTime.utc(2026, 8, 20),
              rule: const OneTimeRecurrence(),
            ),
    ),
    locale: locale,
    zoom: zoom,
    isDark: isDark,
    isPhone: isPhone,
    observers: observers,
  );

  /// The description in a panel of its own.
  Future<void> openText(
    WidgetTester tester, {
    String text = 'squats',
    double zoom = 1,
    bool isPhone = false,
  }) => openApp(
    tester,
    (context) => EventDescriptionSheet.show(
      context,
      initialText: text,
      heading: 'Leg day',
      limit: 2000,
      grandfatheredLength: text.length,
    ),
    zoom: zoom,
    isPhone: isPhone,
  );

  /// Whether the control with the keys stands in [place].
  bool hasKeys(Finder place) => find
      .descendant(
        of: place,
        matching: find.byElementPredicate(
          (e) => e == FocusManager.instance.primaryFocus?.context,
        ),
      )
      .evaluate()
      .isNotEmpty;

  Future<void> press(
    WidgetTester tester,
    LogicalKeyboardKey key, {
    List<LogicalKeyboardKey> held = const [],
  }) async {
    for (final modifier in held) {
      await tester.sendKeyDownEvent(modifier);
    }
    await tester.sendKeyEvent(key);
    for (final modifier in held.reversed) {
      await tester.sendKeyUpEvent(modifier);
    }
    await tester.pumpAndSettle();
  }

  /// ⌃⇥, or ⌃⇧⇥ where it goes [back].
  Future<void> leaveText(WidgetTester tester, {bool back = false}) => press(
    tester,
    LogicalKeyboardKey.tab,
    held: [
      LogicalKeyboardKey.controlLeft,
      if (back) LogicalKeyboardKey.shiftLeft,
    ],
  );

  CodeLineEditingController textOf(WidgetTester tester) =>
      tester.widget<CodeEditor>(editor).controller!;
  FocusNode keysOf(WidgetTester tester) =>
      tester.widget<CodeEditor>(editor).focusNode!;
  double scrolledBy(WidgetTester tester) =>
      tester.widget<SingleChildScrollView>(form).controller!.offset;
  CodeScrollController textScrollOf(WidgetTester tester) =>
      tester.widget<CodeEditor>(editor).scrollController!;

  /// Scrolls the form to its end, past the description.
  Future<void> scrollAway(WidgetTester tester) async {
    final scroll = tester.widget<SingleChildScrollView>(form).controller!;
    scroll.jumpTo(scroll.position.maxScrollExtent);
    await tester.pumpAndSettle();
  }

  /// The caret's line, one of [index] of text that does not wrap, in the
  /// window.
  Rect lineOf(WidgetTester tester, int index) =>
      tester
          .getTopLeft(editor)
          .translate(
            0,
            index * FormMetrics.descriptionLineHeight -
                textScrollOf(tester).verticalScroller.offset,
          ) &
      Size(0, FormMetrics.descriptionLineHeight);

  /// The caret's line stands just under the top line, as a form that went back
  /// to it leaves it.
  void expectUnderHeader(WidgetTester tester) {
    final caret = lineOf(tester, textOf(tester).selection.extentIndex);
    expect(
      caret.top - tester.getRect(header).bottom,
      moreOrLessEquals(FormMetrics.descriptionCellPadding, epsilon: 2),
    );
  }

  /// The nodes that are the form's title to a screen reader.
  List<SemanticsNode> headings(WidgetTester tester, String title) => [
    for (final node in find.semantics.byLabel(title).evaluate())
      if (node.getSemanticsData().headingLevel == 1) node,
  ];

  /// The node of the description that is a text field.
  SemanticsData textFieldOf(WidgetTester tester) {
    final found = <SemanticsData>[];
    bool visit(SemanticsNode node) {
      final data = node.getSemanticsData();
      if (data.flagsCollection.isTextField) found.add(data);
      node.visitChildren(visit);
      return true;
    }

    visit(tester.getSemantics(editor));
    return found.single;
  }

  group('the panel', () {
    testWidgets('is as tall as its rows and grows downwards', (tester) async {
      await openForm(tester);
      final before = tester.getRect(panel);
      final last = tester.getRect(find.byType(FormRowGroup).last);
      expect(
        before.bottom - last.bottom,
        moreOrLessEquals(FormMetrics.bodyBottom, epsilon: 2),
      );
      expect(before.height, lessThan(800 - ShellMetrics.panelWindowMargin));

      // A start and an end come in under All day.
      await click(tester, byId(SemanticsIds.eventAllDay));
      final after = tester.getRect(panel);
      expect(after.top, before.top);
      expect(after.bottom, greaterThan(before.bottom));
    }, variant: mac);

    testWidgets('is shorter than the window while its rows are, and stops at '
        'it, where they scroll', (tester) async {
      const tallest = 800 - ShellMetrics.panelWindowMargin;
      await openForm(tester);
      expect(tester.getSize(panel).height, lessThan(tallest));
      final scroll = tester.widget<SingleChildScrollView>(form).controller!;
      expect(scroll.position.maxScrollExtent, 0);

      await click(tester, editor);
      textOf(tester).text = List.filled(10, 'squats').join('\n');
      await tester.pumpAndSettle();
      expect(tester.getSize(panel).height, tallest);
      expect(scroll.position.maxScrollExtent, greaterThan(0));
    }, variant: mac);

    testWidgets("grows with the description's lines", (tester) async {
      await openForm(tester);
      await click(tester, editor);
      final before = tester.getRect(panel);
      textOf(tester).text = 'one\ntwo';
      await tester.pumpAndSettle();
      final after = tester.getRect(panel);
      expect(after.top, before.top);
      expect(
        after.height - before.height,
        moreOrLessEquals(FormMetrics.descriptionLineHeight, epsilon: 1),
      );
    }, variant: mac);
  });

  testWidgets('the window is dimmed once, under the description of the form '
      'too', (tester) async {
    // Beside both cards.
    const at = Offset(100, 700);
    await openForm(tester);
    final dimmed = await paintedColor(tester, at);
    await click(tester, editor);
    await click(tester, byId(SemanticsIds.eventDescriptionExpand));
    expect(panel, findsNWidgets(2));
    expect(await paintedColor(tester, at), dimmed);
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(panel, findsOneWidget);
    expect(await paintedColor(tester, at), dimmed);
    final scheme = AppTheme.light().colorScheme;
    expect(
      dimmed,
      isSameColorAs(
        Color.alphaBlend(
          scheme.scrim.withValues(alpha: ShellMetrics.panelScrimOpacity),
          scheme.surface,
        ),
        threshold: 0.01,
      ),
    );
  }, variant: mac);

  group("the description's buttons", () {
    for (final live in [true, false]) {
      testWidgets('stand on its first line, clear of the edge and of the text'
          '${live ? '' : ', beside the preview'}', (tester) async {
        await tester.runAsync(
          () async => (await SettingsService.getInstance())
              .setLiveMarkdownRendering(live),
        );
        await openForm(tester);
        final expand = tester.getRect(
          byId(SemanticsIds.eventDescriptionExpand),
        );
        final group = tester.getRect(find.byType(FormRowGroup).first);
        final text = tester.getRect(editor);
        expect(
          expand.top,
          text.top - FormMetrics.descriptionCellPadding + 6,
          reason: '6 from the top of the cell',
        );
        expect(expand.center.dy, text.top + 9);
        expect(group.right - expand.right, 6);
        final first = tester.getRect(
          live
              ? byId(SemanticsIds.eventDescriptionExpand)
              : find.byIcon(Icons.visibility_outlined),
        );
        expect(text.right, lessThanOrEqualTo(first.left));
      }, variant: mac);
    }

    testWidgets('the keys come back to the one that opens the whole text', (
      tester,
    ) async {
      await openForm(tester);
      await click(tester, editor);
      await click(tester, byId(SemanticsIds.eventDescriptionExpand));
      expect(find.byType(EventDescriptionSheet), findsOneWidget);
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(find.byType(EventDescriptionSheet), findsNothing);
      expect(
        find.descendant(
          of: byId(SemanticsIds.eventDescriptionExpand),
          matching: find.byElementPredicate(
            (e) => e == FocusManager.instance.primaryFocus?.context,
          ),
        ),
        findsOneWidget,
      );
    }, variant: mac);
  });

  group('the formatting bar', () {
    testWidgets("is in the title's place while the description has the keys, "
        'and nothing moves', (tester) async {
      final semantics = tester.ensureSemantics();
      await openForm(tester);
      expect(formattingBar, findsNothing);
      expect(find.text('Add event'), findsOneWidget);
      expect(headings(tester, 'Add event'), hasLength(1));
      final form = tester.getRect(panel);
      final text = tester.getRect(editor);
      final title = tester.getRect(find.text('Add event'));

      await click(tester, editor);
      expect(
        find.descendant(of: header, matching: formattingBar),
        findsOneWidget,
      );
      expect(find.text('Add event'), findsNothing);
      // F28: a heading all the same, and always.
      expect(headings(tester, 'Add event'), hasLength(1));
      expect(tester.getRect(panel), form);
      expect(tester.getRect(editor), text);
      final place = tester.getRect(formattingBar);
      expect(
        tester
            .getRect(
              find
                  .descendant(
                    of: formattingBar,
                    matching: find.byType(IconButton),
                  )
                  .first,
            )
            .left,
        title.left,
      );
      expect(
        place.right,
        lessThan(tester.getRect(byId(SemanticsIds.eventSave)).left),
      );
      expect(
        tester.getSize(byId(SemanticsIds.markdownBarShortcut('default_bold'))),
        const Size.square(28),
      );

      // At once, without a frame of the bar fading.
      FocusManager.instance.primaryFocus!.unfocus();
      await tester.pump();
      await tester.pump();
      expect(formattingBar, findsNothing);
      expect(find.text('Add event'), findsOneWidget);
      expect(headings(tester, 'Add event'), hasLength(1));
      await tester.pumpAndSettle();
      semantics.dispose();
    }, variant: mac);

    testWidgets('a click on it leaves the keys in the text', (tester) async {
      await openForm(tester);
      await click(tester, editor);
      await click(
        tester,
        byId(SemanticsIds.markdownBarShortcut('default_bold')),
      );
      expect(textOf(tester).text, '****');
      expect(keysOf(tester).hasPrimaryFocus, isTrue);
      expect(formattingBar, findsOneWidget);
    }, variant: mac);

    testWidgets('its heading menu takes the keys and the pick lands', (
      tester,
    ) async {
      await openForm(tester, description: 'squats');
      await click(tester, editor);
      await click(
        tester,
        byId(SemanticsIds.markdownBarShortcut('default_header')),
      );
      expect(keysOf(tester).hasPrimaryFocus, isFalse);
      expect(formattingBar, findsOneWidget);
      await click(tester, find.text('Heading 2'));
      expect(textOf(tester).text, '## squats');
      expect(keysOf(tester).hasPrimaryFocus, isTrue);
    }, variant: mac);

    for (final (name, leave) in [
      (
        'Esc',
        (WidgetTester tester) => press(tester, LogicalKeyboardKey.escape),
      ),
      (
        'a click outside',
        (WidgetTester tester) async {
          await tester.tapAt(
            tester.getBottomLeft(panel) + const Offset(40, -12),
            kind: PointerDeviceKind.mouse,
          );
          await tester.pumpAndSettle();
        },
      ),
    ]) {
      testWidgets('its heading menu left by $name leaves the text and its keys '
          'as they were', (tester) async {
        await openForm(tester, description: 'squats');
        await click(tester, editor);
        await click(
          tester,
          byId(SemanticsIds.markdownBarShortcut('default_header')),
        );
        expect(find.text('Heading 2'), findsOneWidget);
        await leave(tester);
        expect(find.text('Heading 2'), findsNothing);
        expect(find.byType(EventEditorSheet), findsOneWidget);
        expect(question, findsNothing);
        expect(textOf(tester).text, 'squats');
        expect(keysOf(tester).hasPrimaryFocus, isTrue);
        expect(formattingBar, findsOneWidget);
      }, variant: mac);
    }

    testWidgets('waits for its shortcuts behind the title', (tester) async {
      final loaded = bar.state;
      bar = reading;
      await openForm(tester);
      await click(tester, editor);
      expect(keysOf(tester).hasPrimaryFocus, isTrue);
      expect(formattingBar, findsNothing);
      expect(find.text('Add event'), findsOneWidget);

      reading.show(loaded);
      await tester.pumpAndSettle();
      expect(formattingBar, findsOneWidget);
      expect(find.text('Add event'), findsNothing);
      expect(keysOf(tester).hasPrimaryFocus, isTrue);
    }, variant: mac);

    for (final isPhone in [false, true]) {
      testWidgets('goes as a preview takes the place of the text that has the '
          'keys${isPhone ? ', on the phone as well' : ''}', (tester) async {
        final semantics = tester.ensureSemantics();
        await tester.runAsync(
          () async => (await SettingsService.getInstance())
              .setLiveMarkdownRendering(false),
        );
        await openForm(tester, description: 'squats', isPhone: isPhone);
        keysOf(tester).requestFocus();
        await tester.pump(const Duration(seconds: 1));
        await tester.pumpAndSettle();
        expect(formattingBar, findsOneWidget);

        // A screen reader's press: no pointer goes down to take the keys first.
        tester.semantics.tap(
          find.semantics.byPredicate(
            (node) =>
                node.getSemanticsData().tooltip ==
                lookupAppLocalizations(
                  const Locale('en'),
                ).eventDescriptionPreviewOn,
          ),
        );
        await tester.pumpAndSettle();
        expect(editor, findsNothing);
        expect(formattingBar, findsNothing);
        expect(find.text('Edit event'), findsOneWidget);
        semantics.dispose();
      }, variant: isPhone ? const DefaultTestVariant() : mac);
    }

    testWidgets('goes as another control of the form takes the keys', (
      tester,
    ) async {
      await openForm(tester);
      await click(tester, editor);
      await click(tester, byId(SemanticsIds.eventTitle));
      expect(formattingBar, findsNothing);
      await click(tester, editor);
      await click(tester, byId(SemanticsIds.eventCategory));
      expect(formattingBar, findsNothing);
    }, variant: mac);

    testWidgets('no key stops on it', (tester) async {
      await openForm(tester);
      await click(tester, editor);
      final scope = keysOf(tester).enclosingScope!;
      final inBar = find.descendant(
        of: formattingBar,
        matching: find.byElementPredicate(
          (e) => scope.traversalDescendants.any((node) => node.context == e),
        ),
      );
      expect(inBar, findsNothing);
    }, variant: mac);
  });

  group('the form follows the caret', () {
    testWidgets('and stays where it is while that is in sight', (tester) async {
      await openForm(tester, description: 'one\ntwo');
      await click(tester, editor);
      await tester.pump(const Duration(seconds: 1));
      await tester.pumpAndSettle();
      expect(keysOf(tester).hasFocus, isTrue);
      expect(scrolledBy(tester), 0);
    }, variant: smallest);

    testWidgets('no further than its line needs', (tester) async {
      // A title of some lines, so that the ten of the cell pass the window.
      await openForm(tester, description: '', title: 'Leg day, ' * 16);
      await click(tester, editor);
      final controller = textOf(tester);
      for (var line = 0; line < 9; line++) {
        controller.replaceSelection('line $line');
        controller.applyNewLine();
        await tester.pumpAndSettle();
      }
      final caret = lineOf(tester, controller.selection.extentIndex);
      final place = tester.getRect(panel);
      expect(scrolledBy(tester), greaterThan(0));
      expect(
        place.bottom - caret.bottom,
        moreOrLessEquals(FormMetrics.descriptionCellPadding, epsilon: 2),
      );
    }, variant: smallest);

    testWidgets('back to a line that is out of sight as the text is given the '
        'keys', (tester) async {
      await openForm(tester, description: 'one\ntwo');
      await scrollAway(tester);
      expect(lineOf(tester, 1).bottom, lessThan(tester.getRect(header).bottom));

      keysOf(tester).requestFocus();
      await tester.pumpAndSettle();
      expectUnderHeader(tester);
    }, variant: smallest);

    for (final (name, act) in [
      (
        'a key that moves it',
        (WidgetTester tester) => press(tester, LogicalKeyboardKey.arrowUp),
      ),
      (
        'what is typed',
        (WidgetTester tester) async {
          textOf(tester).replaceSelection('three');
          await tester.pumpAndSettle();
        },
      ),
      (
        'a heading picked from the bar',
        (WidgetTester tester) async {
          await click(
            tester,
            byId(SemanticsIds.markdownBarShortcut('default_header')),
          );
          await click(tester, find.text('Heading 2'));
          expect(textOf(tester).text, contains('## '));
        },
      ),
    ]) {
      testWidgets('back to its line with $name, after the form was scrolled '
          'away from it', (tester) async {
        await openForm(tester, description: 'one\ntwo');
        await click(tester, editor);
        await scrollAway(tester);
        expect(
          lineOf(tester, 1).bottom,
          lessThan(tester.getRect(header).bottom),
        );

        await act(tester);
        expect(keysOf(tester).hasPrimaryFocus, isTrue);
        expectUnderHeader(tester);
      }, variant: smallest);
    }

    testWidgets("to the whole of a line that grew into a heading at the "
        "panel's end", (tester) async {
      await openForm(tester, description: '', title: 'Leg day, ' * 16);
      await click(tester, editor);
      final controller = textOf(tester);
      for (var line = 0; line < 7; line++) {
        controller.replaceSelection('line $line');
        controller.applyNewLine();
        await tester.pumpAndSettle();
      }
      controller.replaceSelection('rows');
      await tester.pumpAndSettle();
      expect(scrolledBy(tester), greaterThan(0));
      final before = tester.getRect(editor).height;

      await click(
        tester,
        byId(SemanticsIds.markdownBarShortcut('default_header')),
      );
      await click(tester, find.text('Heading 1'));
      expect(tester.getRect(editor).height, greaterThan(before));
      expect(
        tester.getRect(panel).bottom - tester.getRect(editor).bottom,
        moreOrLessEquals(FormMetrics.descriptionCellPadding, epsilon: 2),
      );
    }, variant: smallest);

    testWidgets('to the end of what is pasted, past the lines the cell has', (
      tester,
    ) async {
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        (call) async => switch (call.method) {
          'Clipboard.getData' => {
            'text': [
              for (var line = 0; line < 30; line++) 'line $line',
            ].join('\n'),
          },
          'Clipboard.hasStrings' => {'value': true},
          _ => null,
        },
      );
      addTearDown(
        () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          SystemChannels.platform,
          null,
        ),
      );
      await openForm(tester, description: '', title: 'Leg day, ' * 16);
      await click(tester, editor);
      textOf(tester).paste();
      await tester.pumpAndSettle();
      expect(textOf(tester).codeLines.length, 30);
      final caret = lineOf(tester, textOf(tester).selection.extentIndex);
      expect(caret.top, greaterThan(tester.getRect(header).bottom));
      expect(
        tester.getRect(panel).bottom - caret.bottom,
        moreOrLessEquals(FormMetrics.descriptionCellPadding, epsilon: 2),
      );
    }, variant: smallest);
  });

  group('the keyboard alone', () {
    testWidgets('leaves the description for the button beside it and for the '
        'row before', (tester) async {
      await openForm(tester, description: '- squats');
      await click(tester, editor);
      await leaveText(tester);
      expect(hasKeys(byId(SemanticsIds.eventDescriptionExpand)), isTrue);
      expect(formattingBar, findsNothing);

      keysOf(tester).requestFocus();
      await tester.pumpAndSettle();
      await leaveText(tester, back: true);
      expect(hasKeys(byId(SemanticsIds.eventLook)), isTrue);
      expect(textOf(tester).text, '- squats');
    }, variant: mac);

    testWidgets('indents a line of a list, and does not leave the text', (
      tester,
    ) async {
      await openForm(tester, description: '- squats\n- rows');
      await click(tester, editor);
      textOf(tester).selection = const CodeLineSelection.collapsed(
        index: 1,
        offset: 2,
      );
      await press(tester, LogicalKeyboardKey.tab);
      expect(textOf(tester).text, '- squats\n  - rows');
      await press(
        tester,
        LogicalKeyboardKey.tab,
        held: [LogicalKeyboardKey.shiftLeft],
      );
      expect(textOf(tester).text, '- squats\n- rows');
      expect(keysOf(tester).hasPrimaryFocus, isTrue);
    }, variant: mac);

    for (final (name, id, next, open, close) in [
      (
        'Save as template',
        SemanticsIds.eventSaveAsTemplate,
        SemanticsIds.eventDelete,
        find.byType(EventTemplateEditorSheet),
        (WidgetTester tester) => press(tester, LogicalKeyboardKey.escape),
      ),
      (
        'Delete',
        SemanticsIds.eventDelete,
        SemanticsIds.eventClose,
        find.byType(AlertDialog),
        (WidgetTester tester) => click(
          tester,
          find.descendant(
            of: find.byType(AlertDialog),
            matching: find.text('Cancel'),
          ),
        ),
      ),
    ]) {
      testWidgets('goes on from $name after No', (tester) async {
        await openForm(tester, description: 'squats');
        await click(tester, byId(SemanticsIds.eventTitle));
        await tester.ensureVisible(byId(id));
        await tester.pumpAndSettle();
        await click(tester, byId(id));
        expect(open, findsOneWidget);
        await close(tester);
        expect(open, findsNothing);
        expect(find.byType(EventEditorSheet), findsOneWidget);
        expect(hasKeys(byId(id)), isTrue);
        await press(tester, LogicalKeyboardKey.tab);
        expect(hasKeys(byId(next)), isTrue);
      }, variant: mac);
    }

    testWidgets('goes on from the share row that led to Sync & sharing', (
      tester,
    ) async {
      final routes = _Routes();
      await openForm(
        tester,
        description: 'squats',
        share: const ShareNotSyncing(
          ShareAudience(id: 'pair-1', displayName: 'Maria', members: []),
        ),
        observers: [routes],
      );
      await click(tester, byId(SemanticsIds.eventTitle));
      await tester.ensureVisible(byId(SemanticsIds.eventShare));
      await tester.pumpAndSettle();
      await tester.tap(
        byId(SemanticsIds.eventShare),
        kind: PointerDeviceKind.mouse,
      );
      // Taken down before its first frame: the page's blocs are the app's.
      final pushed = routes.pushed.last;
      expect(pushed.settings.name, NavDestinationKind.syncSettings.name);
      pushed.navigator!.removeRoute(pushed);
      await tester.pumpAndSettle();
      expect(hasKeys(byId(SemanticsIds.eventShare)), isTrue);
      await press(tester, LogicalKeyboardKey.tab);
      expect(hasKeys(byId(SemanticsIds.eventSaveAsTemplate)), isTrue);
    }, variant: mac);
  });

  group('text typed under the bar', () {
    testWidgets('and in the large editor is the form\'s after Done', (
      tester,
    ) async {
      await openForm(tester, description: 'squats');
      await click(tester, editor);
      await press(tester, LogicalKeyboardKey.end);
      textOf(tester).replaceSelection(' 5x5');
      await tester.pumpAndSettle();
      await click(tester, byId(SemanticsIds.eventDescriptionExpand));
      final large = tester.widget<CodeEditor>(
        find.descendant(
          of: find.byType(EventDescriptionSheet),
          matching: editor,
        ),
      );
      expect(large.controller!.text, 'squats 5x5');
      large.controller!.text = 'squats 5x5\nrows';
      await tester.pumpAndSettle();
      await click(tester, byId(SemanticsIds.descriptionDone));
      expect(find.byType(EventDescriptionSheet), findsNothing);
      expect(textOf(tester).text, 'squats 5x5\nrows');
      expect(hasKeys(byId(SemanticsIds.eventDescriptionExpand)), isTrue);
    }, variant: mac);

    for (final (name, leave) in [
      (
        'Esc',
        (WidgetTester tester) => press(tester, LogicalKeyboardKey.escape),
      ),
      (
        '✕',
        (WidgetTester tester) => click(tester, byId(SemanticsIds.eventClose)),
      ),
      (
        'a click outside',
        (WidgetTester tester) async {
          await tester.tapAt(
            const Offset(20, 400),
            kind: PointerDeviceKind.mouse,
          );
          await tester.pumpAndSettle();
        },
      ),
    ]) {
      testWidgets('is asked about as the form is left by $name', (
        tester,
      ) async {
        await openForm(tester, description: 'squats');
        await click(tester, editor);
        textOf(tester).text = 'squats 5x5';
        await tester.pumpAndSettle();
        await leave(tester);
        expect(question, findsOneWidget);
        await click(tester, find.text('Keep editing'));
        expect(textOf(tester).text, 'squats 5x5');

        await leave(tester);
        await click(tester, find.text('Discard changes'));
        expect(find.byType(EventEditorSheet), findsNothing);
      }, variant: mac);
    }
  });

  group("the description's text", () {
    String lines(int count) => List.filled(count, 'squats').join('\n');

    for (final isPhone in [false, true]) {
      testWidgets(
        isPhone ? 'keeps its size on the phone' : 'follows the zoom',
        (tester) async {
          final factor = isPhone ? 1 : 2;
          final heights = <double, List<double>>{};
          for (final zoom in const [1.0, 2.0]) {
            final measured = heights[zoom] = [];
            for (final count in const [3, 12]) {
              await openForm(
                tester,
                description: lines(count),
                zoom: zoom,
                isPhone: isPhone,
              );
              measured.add(tester.getSize(editor).height);
              await tester.pumpWidget(const SizedBox.shrink());
              await tester.pumpAndSettle();
            }
            await openText(
              tester,
              text: lines(3),
              zoom: zoom,
              isPhone: isPhone,
            );
            measured.add(
              textScrollOf(tester).contentHeight! -
                  tester.widget<CodeEditor>(editor).padding!.vertical,
            );
            await tester.pumpWidget(const SizedBox.shrink());
            await tester.pumpAndSettle();
          }
          final line = FormMetrics.descriptionLineHeight;
          expect(heights[1.0]!.take(2), [3 * line, 10 * line]);
          for (final (i, height) in heights[2.0]!.indexed) {
            expect(
              height,
              moreOrLessEquals(factor * heights[1.0]![i], epsilon: 1),
            );
          }
        },
        variant: isPhone ? const DefaultTestVariant() : mac,
      );
    }
  });

  group('a line that wraps only while its markers show', () {
    const raw = '**squats** **rows** **bench** **lunges**';

    testWidgets('is whole as the keys come and takes no more as they go', (
      tester,
    ) async {
      await openForm(tester, description: raw, zoom: 2);
      final resting = tester.getSize(editor).height;
      expect(textScrollOf(tester).contentHeight, resting);

      keysOf(tester).requestFocus();
      await tester.pumpAndSettle();
      final typing = tester.getSize(editor).height;
      expect(typing, greaterThan(resting));
      expect(textScrollOf(tester).contentHeight, typing);
      expect(textOf(tester).text, raw);

      await leaveText(tester);
      expect(tester.getSize(editor).height, resting);
    }, variant: mac);

    testWidgets('stays as it is under the heading menu', (tester) async {
      await openForm(tester, description: raw, zoom: 2);
      keysOf(tester).requestFocus();
      await tester.pumpAndSettle();
      final typing = tester.getSize(editor).height;
      await click(
        tester,
        byId(SemanticsIds.markdownBarShortcut('default_header')),
      );
      expect(find.text('Heading 1'), findsOneWidget);
      expect(tester.getSize(editor).height, typing);
      await press(tester, LogicalKeyboardKey.escape);
      expect(tester.getSize(editor).height, typing);
    }, variant: mac);
  });

  group('in every language', () {
    for (final locale in AppLocalizations.supportedLocales) {
      for (final zoom in const [1.0, 1.3, 2.0]) {
        testWidgets('the top line is one line in ${locale.languageCode} at a '
            'zoom of $zoom, with the title and with the bar', (tester) async {
          final l10n = lookupAppLocalizations(locale);
          for (final (description, title) in [
            (null, l10n.addEvent),
            ('squats', l10n.editEvent),
          ]) {
            final errors = await layoutErrorsDuring(() async {
              await openForm(
                tester,
                description: description,
                locale: locale,
                zoom: zoom,
                isDark: description != null,
              );
              expect(tester.getSize(header).height, FormMetrics.headerHeight);
              final paragraph = tester.renderObject<RenderParagraph>(
                find.text(title),
              );
              expect(paragraph.didExceedMaxLines, isFalse);

              keysOf(tester).requestFocus();
              await tester.pumpAndSettle();
              expect(formattingBar, findsOneWidget);
              expect(tester.getSize(header).height, FormMetrics.headerHeight);
            });
            expect(errors, isEmpty);
            await tester.pumpWidget(const SizedBox.shrink());
            await tester.pumpAndSettle();
          }
        }, variant: smallest);
      }
    }
  });

  group('every control has a name and a target of its own', () {
    for (final variant in const [mac, smallest]) {
      for (final (name, open) in [
        ('a new event', (WidgetTester tester) => openForm(tester)),
        (
          'a full one, its description typed in',
          (WidgetTester tester) async {
            await openForm(tester, description: '- [ ] squats\n- rows');
            keysOf(tester).requestFocus();
            await tester.pumpAndSettle();
            expect(formattingBar, findsOneWidget);
          },
        ),
        (
          "the description's own panel",
          (WidgetTester tester) =>
              openText(tester, text: '- [ ] squats\n- rows'),
        ),
      ]) {
        testWidgets('in $name', (tester) async {
          final semantics = tester.ensureSemantics();
          await open(tester);
          final field = textFieldOf(tester);
          expect(field.label, 'Description');
          expect(field.hasAction(SemanticsAction.tap), isTrue);
          // Nothing round the field says its name or takes its press again.
          final around = tester.getSemantics(editor).getSemanticsData();
          expect(
            around.flagsCollection.isTextField ||
                around.label.isEmpty && !around.hasAction(SemanticsAction.tap),
            isTrue,
          );
          for (final guideline in const [
            labeledTapTargetGuideline,
            _ControlTargetGuideline(),
          ]) {
            await expectLater(tester, meetsGuideline(guideline));
          }
          semantics.dispose();
        }, variant: variant);
      }
    }
  });

  for (final (name, open) in [
    ('the form', (WidgetTester tester) => openForm(tester, isPhone: true)),
    (
      "the description's own sheet",
      (WidgetTester tester) => openText(tester, isPhone: true),
    ),
  ]) {
    testWidgets('on the phone the field of $name has no name', (tester) async {
      final semantics = tester.ensureSemantics();
      await open(tester);
      expect(textFieldOf(tester).label, isEmpty);
      semantics.dispose();
    });
  }

  group("the description's own panel", () {
    testWidgets('fills the window, with the bar under its top line', (
      tester,
    ) async {
      await openText(tester);
      expect(
        tester.getSize(panel).height,
        800 - ShellMetrics.panelWindowMargin,
      );
      final place = tester.getRect(formattingBar);
      expect(place.top, tester.getRect(header).bottom);
      expect(
        place.height,
        MarkdownBarMetrics.buttonSize + 2 * MarkdownBarMetrics.verticalPadding,
      );
      expect(
        place.bottom,
        lessThan(tester.getRect(find.byType(ModernEditorWrapper)).top),
      );
      // The text to the panel's end: no bar is left under it.
      expect(
        tester.getRect(panel).bottom -
            tester.getRect(find.byType(ModernEditorWrapper)).bottom,
        lessThanOrEqualTo(1),
      );
    }, variant: mac);

    for (final zoom in const [1.0, 2.0]) {
      testWidgets('keeps the place of the bar until its shortcuts are read, at '
          'a zoom of $zoom', (tester) async {
        final loaded = bar.state;
        bar = reading;
        await openText(tester, zoom: zoom);
        expect(formattingBar, findsNothing);
        final text = tester.getRect(find.byType(ModernEditorWrapper));

        reading.show(const MarkdownBarError('unreadable'));
        await tester.pumpAndSettle();
        expect(tester.getRect(find.byType(ModernEditorWrapper)), text);

        reading.show(loaded);
        await tester.pumpAndSettle();
        expect(formattingBar, findsOneWidget);
        expect(tester.getRect(find.byType(ModernEditorWrapper)), text);
      }, variant: mac);
    }

    testWidgets('is left by the keyboard for its first control and its last, '
        'past the bar', (tester) async {
      await openText(tester, text: '- squats\n- rows');
      expect(keysOf(tester).hasPrimaryFocus, isTrue);
      textOf(tester).selection = const CodeLineSelection.collapsed(
        index: 1,
        offset: 2,
      );
      await press(tester, LogicalKeyboardKey.tab);
      expect(textOf(tester).text, '- squats\n  - rows');

      await leaveText(tester);
      expect(hasKeys(byId(SemanticsIds.descriptionClose)), isTrue);
      keysOf(tester).requestFocus();
      await tester.pumpAndSettle();
      await leaveText(tester, back: true);
      expect(hasKeys(byId(SemanticsIds.descriptionDone)), isTrue);
      expect(textOf(tester).text, '- squats\n  - rows');
    }, variant: mac);

    testWidgets('leaves the text room in the smallest window at 2.0', (
      tester,
    ) async {
      final errors = await layoutErrorsDuring(() => openText(tester, zoom: 2));
      expect(errors, isEmpty);
      expect(
        tester.getSize(find.byType(ModernEditorWrapper)).height,
        greaterThan(4 * FormMetrics.descriptionLineHeight),
      );
    }, variant: smallest);
  });
}

/// [MinimumTapTargetGuideline] at the Mac's 28 for the controls: a text is as
/// high as its lines, in a row that is higher.
class _ControlTargetGuideline extends MinimumTapTargetGuideline {
  const _ControlTargetGuideline()
    : super(
        size: const Size(28, 28),
        link: 'docs/macos-calendar-forms-spec.md',
      );

  @override
  bool shouldSkipNode(SemanticsNode node) {
    var isText = node.flagsCollection.isTextField;
    node.visitChildren((child) {
      isText = isText || child.flagsCollection.isTextField;
      return !isText;
    });
    return isText || super.shouldSkipNode(node);
  }
}

/// A bar whose shortcuts are read when the test says so.
class _ReadingBar extends MarkdownBarBloc {
  _ReadingBar(MarkdownBarService service) : super(barService: service);

  @override
  void add(MarkdownBarEvent event) {}

  void show(MarkdownBarState state) => emit(state);
}

class _Routes extends NavigatorObserver {
  final pushed = <Route<dynamic>>[];

  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) =>
      pushed.add(route);
}
