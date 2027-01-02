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
import 'package:anta/models/recurrence_rule.dart';
import 'package:anta/services/markdown_bar_service.dart';
import 'package:anta/services/settings_service.dart';
import 'package:anta/widgets/event_description_sheet.dart';
import 'package:anta/widgets/event_editor_sheet.dart';
import 'package:anta/widgets/form_rows.dart';
import 'package:anta/widgets/markdown_bar.dart';
import 'package:anta/widgets/modern_editor_wrapper.dart';

import '../database/support/db_test_support.dart';
import '../goldens/support/golden_fonts.dart';
import '../support/mac_layout_variant.dart';
import 'support/layout_errors.dart';

/// The event form on the Mac (`docs/macos-calendar-forms.md`, slice 6): as tall
/// as its rows, its description's formatting bar in the top line, and a form
/// that follows the caret and nothing more. In the phone's own font, which
/// stands in for the system's.
///
/// **Platform trap.** The fork resolves its platform flags once per test
/// process, so they are read under the macOS override before any editor is
/// built, and the phone's cases stay in `event_editor_sheet_description_test`.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const mac = MacLayoutVariant();
  const smallest = MacLayoutVariant(
    surface: Size(ShellMetrics.windowMinWidth, ShellMetrics.windowMinHeight),
  );

  late AppDatabase db;
  late MarkdownBarBloc bar;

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
    bar = MarkdownBarBloc(barService: await MarkdownBarService.forTesting(db))
      ..add(const LoadMarkdownBar());
    await bar.stream.firstWhere((state) => state is MarkdownBarLoaded);
  });

  tearDown(() async {
    await bar.close();
    MarkdownBarService.reset();
    SettingsService.reset();
    await db.close();
  });

  Finder byId(String id) => find.byWidgetPredicate(
    (widget) => widget is Semantics && widget.properties.identifier == id,
  );
  final panel = byId(SemanticsIds.panel);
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
  }) async {
    await tester.pumpWidget(
      BlocProvider<MarkdownBarBloc>.value(
        value: bar,
        child: MaterialApp(
          theme: isDark ? AppTheme.dark() : AppTheme.light(),
          locale: locale,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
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
    expect(panel, findsOneWidget);
  }

  Future<void> openForm(
    WidgetTester tester, {
    String? description,
    String title = 'Leg day',
    Locale locale = const Locale('en'),
    double zoom = 1,
    bool isDark = false,
  }) => openApp(
    tester,
    (context) => EventEditorSheet.show(
      context,
      defaultDate: DateTime.utc(2026, 8, 20),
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
  );

  CodeLineEditingController textOf(WidgetTester tester) =>
      tester.widget<CodeEditor>(editor).controller!;
  FocusNode keysOf(WidgetTester tester) =>
      tester.widget<CodeEditor>(editor).focusNode!;
  double scrolledBy(WidgetTester tester) =>
      tester.widget<SingleChildScrollView>(form).controller!.offset;

  /// The caret's line, one of [index] of text that does not wrap, in the
  /// window.
  Rect lineOf(WidgetTester tester, int index) =>
      tester
          .getTopLeft(editor)
          .translate(0, index * FormMetrics.descriptionLineHeight) &
      Size(0, FormMetrics.descriptionLineHeight);

  /// The nodes that are the form's title to a screen reader.
  List<SemanticsNode> headings(WidgetTester tester, String title) => [
    for (final node in find.semantics.byLabel(title).evaluate())
      if (node.getSemanticsData().headingLevel == 1) node,
  ];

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

    testWidgets('stops at the window, and its rows scroll', (tester) async {
      await openForm(tester);
      expect(
        tester.getSize(panel).height,
        480 - ShellMetrics.panelWindowMargin,
      );
      final scroll = tester.widget<SingleChildScrollView>(form).controller!;
      expect(scroll.position.maxScrollExtent, greaterThan(0));
    }, variant: smallest);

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
        place.left,
        greaterThanOrEqualTo(
          tester.getRect(byId(SemanticsIds.eventClose)).right,
        ),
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

    testWidgets('no key stops on it: it would be gone with the text\'s', (
      tester,
    ) async {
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
      final scroll = tester.widget<SingleChildScrollView>(form).controller!;
      scroll.jumpTo(scroll.position.maxScrollExtent);
      await tester.pumpAndSettle();
      final end = tester.getRect(header).bottom;
      expect(lineOf(tester, 1).bottom, lessThan(end));

      keysOf(tester).requestFocus();
      await tester.pumpAndSettle();
      final caret = lineOf(tester, textOf(tester).selection.extentIndex);
      expect(
        caret.top - end,
        moreOrLessEquals(FormMetrics.descriptionCellPadding, epsilon: 2),
      );
    }, variant: smallest);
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

  group("the description's own panel", () {
    Future<void> openText(WidgetTester tester, {double zoom = 1}) => openApp(
      tester,
      (context) => EventDescriptionSheet.show(
        context,
        initialText: 'squats',
        heading: 'Leg day',
        limit: 2000,
        grandfatheredLength: 6,
      ),
      zoom: zoom,
    );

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

    testWidgets('has it without the keys as well, and gives them back to the '
        'text after a click', (tester) async {
      await openText(tester);
      await click(
        tester,
        byId(SemanticsIds.markdownBarShortcut('default_bold')),
      );
      expect(textOf(tester).text, contains('**'));
      expect(keysOf(tester).hasPrimaryFocus, isTrue);
      keysOf(tester).unfocus();
      await tester.pumpAndSettle();
      expect(formattingBar, findsOneWidget);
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
