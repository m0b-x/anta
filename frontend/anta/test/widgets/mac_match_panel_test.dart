import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:anta/constants/app_theme.dart';
import 'package:anta/constants/note_search_metrics.dart';
import 'package:anta/constants/semantics_ids.dart';
import 'package:anta/l10n/app_localizations.dart';
import 'package:anta/utils/re_editor_search_controller.dart';
import 'package:anta/widgets/focus_ring.dart';
import 'package:anta/widgets/form_rows.dart';
import 'package:anta/widgets/note_match_list_sheet.dart';
import 'package:anta/widgets/note_search_bar/mac_pill.dart';

import '../goldens/support/golden_fonts.dart';
import '../support/mac_layout_variant.dart';
import 'support/layout_errors.dart';

/// [count] lines with "squat" once in each.
String _lines(int count) =>
    [for (var i = 1; i <= count; i++) 'back squat $i x 5'].join('\n');

/// The list of a find's matches as the Mac's panel: a number to type or to
/// move by the arrows, and a row for each match.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    await loadGoldenFonts();
    await loadMacFontStandIn();
  });

  late final panel = find.bySemanticsIdentifier(SemanticsIds.panel);
  final list = find.byType(ListView);
  final number = find.byType(EditableText);
  final go = find.widgetWithIcon(IconButton, Icons.arrow_forward_rounded);
  final l10n = lookupAppLocalizations(const Locale('en'));

  /// What the panel was left with, null while it is open.
  ({int? index})? left;
  setUp(() => left = null);

  Future<ReEditorSearchController> open(
    WidgetTester tester,
    String note, {
    int current = 0,
    Locale locale = const Locale('en'),
    double zoom = 1,
    bool isDark = false,
    Size surface = const Size(1280, 800),
  }) async {
    useMacLayout(tester, surface: surface);
    final search = ReEditorSearchController()
      ..openSearch()
      ..updateContent(note)
      ..searchImmediate('squat')
      ..goToMatch(current);
    addTearDown(search.dispose);
    await tester.pumpWidget(
      MaterialApp(
        key: UniqueKey(),
        theme: (isDark ? AppTheme.dark : AppTheme.light)(),
        locale: locale,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(
            context,
          ).copyWith(textScaler: TextScaler.linear(zoom)),
          child: child!,
        ),
        home: Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () async => left = (
                index: await NoteMatchListSheet.show(
                  context,
                  searchController: search,
                  hapticsEnabled: false,
                  focusJumpField: true,
                ),
              ),
              child: const Text('open'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'), kind: PointerDeviceKind.mouse);
    await tester.pumpAndSettle();
    return search;
  }

  Finder lineNumber(int line) =>
      find.descendant(of: list, matching: find.text('$line'));

  Finder row(int line) =>
      find.ancestor(of: lineNumber(line), matching: find.byType(InkWell));

  /// The lines whose rows the number in the field leads to.
  List<int> targets(WidgetTester tester) => [
    for (final container in tester.widgetList<Container>(
      find.descendant(of: list, matching: find.byType(Container)),
    ))
      if ((container.foregroundDecoration as BoxDecoration?)?.border is Border)
        int.parse(
          tester
              .widget<Text>(
                find
                    .descendant(
                      of: find.byWidget(container),
                      matching: find.byType(Text),
                    )
                    .first,
              )
              .data!,
        ),
  ];

  /// The caption, without the ones that only hold its room.
  Finder caption(String text) => find.text(text).hitTestable();

  String typed(WidgetTester tester) =>
      tester.widget<EditableText>(number).controller.text;

  bool canGo(WidgetTester tester) =>
      tester.widget<IconButton>(go).onPressed != null;

  Future<void> press(WidgetTester tester, LogicalKeyboardKey key) async {
    await tester.sendKeyEvent(key);
    await tester.pumpAndSettle();
  }

  testWidgets('opens on the current match, the keys in the number', (
    tester,
  ) async {
    await open(tester, _lines(100), current: 49);
    expect(
      tester.getCenter(row(50)).dy,
      moreOrLessEquals(tester.getCenter(list).dy, epsilon: 1),
    );
    expect(
      tester.widget<EditableText>(number).focusNode.hasPrimaryFocus,
      isTrue,
    );
    final ring = find
        .ancestor(of: number, matching: find.byType(FocusRing))
        .first;
    final colors = Theme.of(tester.element(ring)).colorScheme;
    expect(
      tester
          .widgetList<DecoratedBox>(
            find.descendant(of: ring, matching: find.byType(DecoratedBox)),
          )
          .map((box) => (box.decoration as BoxDecoration).border?.top.color),
      contains(colors.primary),
    );
    expect(targets(tester), isEmpty);
    expect(canGo(tester), isFalse);
  });

  testWidgets('goes through its rows by the arrows, from the current one, and '
      'to one by Return', (tester) async {
    await open(tester, _lines(5), current: 1);
    tester.takeAnnouncements();
    for (final (key, line) in const [
      (LogicalKeyboardKey.arrowDown, 3),
      (LogicalKeyboardKey.arrowDown, 4),
      (LogicalKeyboardKey.arrowDown, 5),
      (LogicalKeyboardKey.arrowDown, 5),
      (LogicalKeyboardKey.arrowUp, 4),
    ]) {
      await press(tester, key);
      expect(typed(tester), '$line');
      expect(targets(tester), [line]);
      // The keys stay in the number, so a screen reader hears the row.
      expect(tester.takeAnnouncements().map((said) => said.message), [
        'Line $line, back squat $line x 5',
      ]);
    }
    await tester.enterText(number, '2');
    await tester.pumpAndSettle();
    expect(targets(tester), [2]);
    expect(tester.takeAnnouncements(), isEmpty);
    await press(tester, LogicalKeyboardKey.arrowDown);
    await press(tester, LogicalKeyboardKey.arrowDown);
    expect(left, isNull);
    await press(tester, LogicalKeyboardKey.enter);
    await tester.testTextInput.receiveAction(TextInputAction.go);
    await tester.pumpAndSettle();
    expect(left?.index, 3);
  });

  testWidgets('scrolls by the arrows only as far as the next row needs', (
    tester,
  ) async {
    await open(tester, _lines(100));
    final top = tester.getRect(row(2));
    await press(tester, LogicalKeyboardKey.arrowDown);
    expect(tester.getRect(row(2)), top);
    for (var i = 0; i < 20; i++) {
      await press(tester, LogicalKeyboardKey.arrowDown);
    }
    expect(
      tester.getRect(row(22)).bottom,
      moreOrLessEquals(tester.getRect(list).bottom, epsilon: 1),
    );
    for (var i = 0; i < 30; i++) {
      await press(tester, LogicalKeyboardKey.arrowUp);
    }
    expect(tester.getRect(row(2)), top);
  });

  testWidgets('goes to a number that was typed, by Return or by the button', (
    tester,
  ) async {
    for (final act in <Future<void> Function()>[
      () => tester.testTextInput.receiveAction(TextInputAction.go),
      () => tester.tap(go),
    ]) {
      await open(tester, _lines(100));
      await tester.enterText(number, '42');
      await tester.pumpAndSettle();
      expect(targets(tester), [42]);
      expect(
        tester.getCenter(row(42)).dy,
        moreOrLessEquals(tester.getCenter(list).dy, epsilon: 1),
      );
      await act();
      await tester.pumpAndSettle();
      expect(left?.index, 41);
    }
  });

  testWidgets('says the numbers there are for one without a match, and goes '
      'nowhere by it', (tester) async {
    await open(tester, _lines(3));
    final before = tester.getRect(panel);
    expect(caption(l10n.matchCountLabel(3)), findsOne);
    for (final wrong in const ['7', '0']) {
      await tester.enterText(number, wrong);
      await tester.pumpAndSettle();
      final colors = Theme.of(tester.element(list)).colorScheme;
      expect(
        tester.widget<Text>(caption(l10n.enterMatchNumber(1, 3))).style?.color,
        colors.error,
      );
      expect(caption(l10n.matchCountLabel(3)), findsNothing);
      expect(targets(tester), isEmpty);
      expect(canGo(tester), isFalse);
      expect(tester.getRect(panel), before);
      await tester.testTextInput.receiveAction(TextInputAction.go);
      await tester.pumpAndSettle();
      expect(left, isNull);
      expect(
        tester.widget<EditableText>(number).focusNode.hasPrimaryFocus,
        isTrue,
      );
    }
    await tester.enterText(number, '');
    await tester.pumpAndSettle();
    expect(caption(l10n.matchCountLabel(3)), findsOne);
  });

  testWidgets('goes to a row that is clicked', (tester) async {
    await open(tester, _lines(3));
    await tester.tap(row(3), kind: PointerDeviceKind.mouse);
    await tester.pumpAndSettle();
    expect(left?.index, 2);
  });

  testWidgets('is left with nothing by ✕, by Escape and by a click beside it', (
    tester,
  ) async {
    for (final act in <Future<void> Function()>[
      () => tester.tap(find.byTooltip(l10n.close)),
      () => tester.sendKeyEvent(LogicalKeyboardKey.escape),
      () => tester.tapAt(const Offset(20, 700)),
    ]) {
      await open(tester, _lines(3));
      await act();
      await tester.pumpAndSettle();
      expect(left, (index: null));
      expect(panel, findsNothing);
    }
  });

  testWidgets('is as tall as its rows, and scrolls where that is more than '
      'three fifths of the window', (tester) async {
    const extent = NoteSearchMetrics.macMatchRowExtent;
    await open(tester, _lines(1));
    final one = tester.getSize(panel).height;
    await open(tester, _lines(3));
    expect(tester.getSize(panel).height - one, 2 * extent);
    expect(tester.getRect(row(1)).height, extent - 1);
    expect(tester.getRect(row(3)).height, extent);

    await open(tester, _lines(100));
    expect(tester.getSize(panel).height, 480);
    await tester.enterText(number, '100');
    await tester.pumpAndSettle();
    expect(
      tester.getRect(row(100)).bottom,
      lessThan(tester.getRect(panel).bottom),
    );
  });

  testWidgets('has each row as one node, the current one selected', (
    tester,
  ) async {
    await open(tester, _lines(3), current: 1);
    for (final line in const [1, 2, 3]) {
      final node = tester.getSemantics(row(line));
      expect(
        node.getSemanticsData(),
        isSemantics(
          label: l10n.matchAtLine(line),
          value: 'back squat $line x 5',
          isButton: true,
          hasSelectedState: true,
          isSelected: line == 2,
          hasTapAction: true,
        ),
      );
      expect(node.childrenCount, 0);
    }
  });

  testWidgets('loses its rows with the last match, and still closes', (
    tester,
  ) async {
    final search = await open(tester, _lines(3));
    await press(tester, LogicalKeyboardKey.arrowDown);
    search.updateContent('nothing');
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await tester.pumpAndSettle();
    expect(list, findsNothing);
    expect(find.text(l10n.noSearchResults), findsOne);
    await press(tester, LogicalKeyboardKey.escape);
    expect(left, (index: null));
  });

  for (final locale in AppLocalizations.supportedLocales) {
    testWidgets('has every number and the field\'s hint whole at every zoom, '
        '$locale', (tester) async {
      final note = _lines(1200);
      for (final surface in const [Size(1280, 800), Size(700, 480)]) {
        for (final zoom in const [0.85, 1.0, 1.5, 2.0]) {
          final reason = '$surface at $zoom';
          final errors = await layoutErrorsDuring(
            () => open(
              tester,
              note,
              current: 1199,
              locale: locale,
              zoom: zoom,
              surface: surface,
            ),
          );
          expect(errors, isEmpty, reason: reason);
          final last = tester.renderObject<RenderParagraph>(
            find.descendant(
              of: lineNumber(1200),
              matching: find.byType(RichText),
            ),
          );
          expect(
            last.size.width,
            greaterThanOrEqualTo(last.getMaxIntrinsicWidth(double.infinity)),
            reason: reason,
          );
          final hint = tester.renderObject<RenderParagraph>(
            find.descendant(
              of: find.descendant(
                of: find.byType(MacPillInput),
                matching: find.text(
                  lookupAppLocalizations(locale).matchNumberHint,
                ),
              ),
              matching: find.byType(RichText),
            ),
          );
          expect(
            tester.getRect(number).center.dy,
            moreOrLessEquals(
              tester.getRect(find.byType(MacPill)).center.dy,
              epsilon: 0.5,
            ),
            reason: reason,
          );
          expect(hint.didExceedMaxLines, isFalse, reason: reason);
          expect(
            hint.size.width,
            greaterThanOrEqualTo(hint.getMaxIntrinsicWidth(double.infinity)),
            reason: reason,
          );
          expect(tester.getSize(row(1200)).width, greaterThan(200));
        }
      }
    });
  }

  for (final isDark in const [false, true]) {
    testWidgets('has words that read on every row, '
        '${isDark ? 'dark' : 'light'}', (tester) async {
      await open(tester, _lines(3), current: 1, isDark: isDark);
      final colors = Theme.of(tester.element(list)).colorScheme;
      for (final line in const [1, 2, 3]) {
        final ground = line == 2
            ? colors.secondaryContainer
            : tester
                  .widget<Material>(
                    find
                        .descendant(
                          of: find.ancestor(
                            of: row(line),
                            matching: find.byType(FormRowShell),
                          ),
                          matching: find.byType(Material),
                        )
                        .first,
                  )
                  .color!;
        final texts = tester.renderObjectList<RenderParagraph>(
          find.descendant(of: row(line), matching: find.byType(RichText)),
        );
        expect(texts, hasLength(2));
        for (final text in texts) {
          text.text.visitChildren((span) {
            final style = text.text.style!.merge(span.style);
            final under = Color.alphaBlend(
              style.backgroundColor ?? Colors.transparent,
              ground,
            );
            expect(
              _contrast(style.color!, under),
              greaterThanOrEqualTo(4.5),
              reason: 'line $line: ${span.toPlainText()}',
            );
            return true;
          });
        }
      }
    });
  }
}

double _contrast(Color a, Color b) {
  final lights = [a.computeLuminance(), b.computeLuminance()]..sort();
  return (lights.last + 0.05) / (lights.first + 0.05);
}
