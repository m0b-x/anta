import 'dart:async';

import 'package:anta/constants/app_theme.dart';
import 'package:anta/constants/semantics_ids.dart';
import 'package:anta/l10n/app_localizations.dart';
import 'package:anta/l10n/app_localizations_en.dart';
import 'package:anta/models/counter.dart';
import 'package:anta/services/unsaved_work_registry.dart';
import 'package:anta/widgets/value_stepper.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get_it/get_it.dart';
import 'package:material_ui/material_ui.dart';

import '../goldens/support/golden_fonts.dart';
import '../support/mac_layout_variant.dart';

/// What a [ValueStepper] does with what is typed in it: written by Return, Tab,
/// a click elsewhere, the page that leaves and a quit, and by nothing else — not
/// by a window that hides, and not by a row that is built anew.
void main() {
  final l10n = AppLocalizationsEn();

  late FocusNode row;
  late ValueNotifier<String?> asked;
  late ValueDraft draft;
  late bool canStore;
  late UnsavedWorkRegistry unsaved;
  late List<int> stored;
  late List<int> steps;

  /// What storing waits for, where a case holds it.
  Completer<void>? storing;

  ValueDraft newDraft() => ValueDraft(
    canStore: () => canStore,
    scopeOf: (_) => CounterScope.global,
    onLost: () {},
  );

  setUpAll(() async {
    await loadGoldenFonts();
    await loadMacFontStandIn();
  });

  setUp(() {
    row = FocusNode(debugLabel: 'row');
    asked = ValueNotifier(null);
    canStore = true;
    draft = newDraft();
    stored = [];
    steps = [];
    storing = null;
    unsaved = UnsavedWorkRegistry();
    GetIt.I.registerSingleton(unsaved);
  });

  tearDown(() async {
    draft.dispose();
    await GetIt.I.unregister<UnsavedWorkRegistry>();
    row.dispose();
    asked.dispose();
  });

  Future<void> pump(
    WidgetTester tester, {
    int? value = 7,
    int step = 2,
    double textScale = 1,
    Key? key,
  }) => tester.pumpWidget(
    MaterialApp(
      theme: AppTheme.light(),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(
          context,
        ).copyWith(textScaler: TextScaler.linear(textScale)),
        child: child!,
      ),
      home: Scaffold(
        body: Column(
          children: [
            const TextField(key: ValueKey('elsewhere')),
            Focus(
              focusNode: row,
              child: Align(
                alignment: Alignment.centerRight,
                child: ValueStepper(
                  key: key,
                  id: 'a',
                  draft: draft,
                  asked: asked,
                  name: 'Sets',
                  value: value,
                  step: step,
                  onStep: steps.add,
                  onSet: (value) async {
                    await storing?.future;
                    stored.add(value);
                  },
                  onLeft: ({required byKey}) => row.requestFocus(),
                ),
              ),
            ),
          ],
        ),
      ),
    ),
  );

  final field = find.descendant(
    of: find.byType(ValueStepper),
    matching: find.byType(TextField),
  );
  final value = find.byTooltip(l10n.counterSetValue);

  /// Clicks the value and types [text] over it.
  Future<void> type(WidgetTester tester, String text) async {
    await tester.tap(value);
    await tester.pump();
    await tester.enterText(field, text);
    await tester.pump();
  }

  void testMac(String what, WidgetTesterCallback body) =>
      testWidgets(what, (tester) async {
        useMacLayout(tester);
        await body(tester);
      });

  testMac('a click opens the value with the number selected', (tester) async {
    await pump(tester);
    await tester.tap(value);
    await tester.pump();

    final text = tester.widget<TextField>(field).controller!;
    expect(text.text, '7');
    expect(text.selection, const TextSelection(baseOffset: 0, extentOffset: 1));
    expect(tester.widget<TextField>(field).focusNode!.hasFocus, isTrue);
  });

  for (final (what, key) in [
    ('Return', LogicalKeyboardKey.enter),
    ('Enter of the number pad', LogicalKeyboardKey.numpadEnter),
    ('Tab', LogicalKeyboardKey.tab),
  ]) {
    testMac('$what stores it and gives the keys to the row', (tester) async {
      await pump(tester);
      await type(tester, '12');
      await tester.sendKeyEvent(key);
      await tester.pump();

      expect(stored, [12]);
      expect(field, findsNothing);
      expect(row.hasPrimaryFocus, isTrue);
    });
  }

  testMac('the Return that opened it, held down, does not store it', (
    tester,
  ) async {
    await pump(tester);
    await tester.sendKeyDownEvent(LogicalKeyboardKey.enter);
    asked.value = 'a';
    await tester.pump();
    await tester.sendKeyRepeatEvent(LogicalKeyboardKey.enter);
    await tester.pump();
    expect(field, findsOneWidget);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.enter);
  });

  testMac('a click on nothing stores it', (tester) async {
    await pump(tester);
    await type(tester, '12');
    await tester.tapAt(const Offset(300, 500));
    await tester.pump();

    expect(stored, [12]);
    expect(field, findsNothing);
    expect(row.hasPrimaryFocus, isTrue);
  });

  testMac('a click in another field stores it and leaves the keys there', (
    tester,
  ) async {
    await pump(tester);
    await type(tester, '12');
    await tester.tap(find.byKey(const ValueKey('elsewhere')));
    await tester.pump();

    expect(stored, [12]);
    expect(field, findsNothing);
    expect(
      tester
          .state<EditableTextState>(find.byType(EditableText))
          .widget
          .focusNode
          .hasFocus,
      isTrue,
    );
  });

  testMac('the keys taken elsewhere store it', (tester) async {
    await pump(tester);
    await type(tester, '12');
    FocusManager.instance.primaryFocus!.unfocus();
    await tester.pump();

    expect(stored, [12]);
    expect(field, findsNothing);
  });

  testMac('another app in front stores nothing, and it is typed on', (
    tester,
  ) async {
    // As it does on the Mac: it chose as the binding was made, for Android.
    FocusManager.instance.listenToApplicationLifecycleChangesIfSupported();
    await pump(tester);
    await type(tester, '12');
    final held = FocusManager.instance.primaryFocus!;
    final binding = tester.binding
      ..handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    addTearDown(
      () => binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed),
    );
    await tester.pump();
    expect(held.hasFocus, isFalse);
    expect(stored, isEmpty);
    expect(field, findsOneWidget);

    binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pump();
    expect(held.hasFocus, isTrue);
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pump();
    expect(stored, [12]);
  });

  testMac('Esc puts back what was there', (tester) async {
    await pump(tester);
    await type(tester, '12');
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pump();

    expect(stored, isEmpty);
    expect(field, findsNothing);
    expect(find.text('7'), findsOneWidget);
    expect(row.hasPrimaryFocus, isTrue);
  });

  for (final (what, text) in [
    ('an empty field', ''),
    ('a lone minus', '-'),
    ('a number past what is stored', '99999999999999999999'),
    ('the number that was there', '7'),
  ]) {
    testMac('$what stores nothing', (tester) async {
      await pump(tester);
      await type(tester, text);
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pump();

      expect(stored, isEmpty);
      expect(find.text('7'), findsOneWidget);
    });
  }

  testMac('a number below none is one, and letters are not taken', (
    tester,
  ) async {
    await pump(tester);
    await type(tester, '-12');
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pump();
    expect(stored, [-12]);

    await type(tester, '1a');
    expect(tester.widget<TextField>(field).controller!.text, isNot('1a'));
  });

  testMac('the value changed beneath while it is typed: the typed one is '
      'stored, and Esc shows the other', (tester) async {
    await pump(tester);
    await type(tester, '12');
    await pump(tester, value: 30);
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pump();
    expect(stored, [12]);

    await type(tester, '13');
    await pump(tester, value: 40);
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pump();
    expect(stored, [12]);
    expect(find.text('40'), findsOneWidget);
  });

  testMac('the value changed beneath, and the number left as it was: nothing '
      'is put over it', (tester) async {
    await pump(tester);
    await tester.tap(value);
    await tester.pump();
    await pump(tester, value: 30);
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pump();

    expect(stored, isEmpty);
    expect(find.text('30'), findsOneWidget);
  });

  testMac(
    'built anew with a number typed, it is typed on where the caret was',
    (tester) async {
      await pump(tester, key: const ValueKey(1));
      await type(tester, '123');
      tester.widget<TextField>(field).controller!.selection =
          const TextSelection.collapsed(offset: 1);
      await pump(tester, key: const ValueKey(2));
      await tester.pump();

      expect(stored, isEmpty);
      final text = tester.widget<TextField>(field);
      expect(text.focusNode!.hasPrimaryFocus, isTrue);
      expect(text.controller!.text, '123');
      expect(
        text.controller!.selection,
        const TextSelection.collapsed(offset: 1),
      );
      expect(tester.testTextInput.hasAnyClients, isTrue);
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      expect(stored, [123]);
    },
  );

  testMac('out of the tree it keeps the number typed, which the page stores as '
      'it goes', (tester) async {
    await pump(tester);
    await type(tester, '12');
    await tester.pumpWidget(const SizedBox.shrink());
    expect(stored, isEmpty);

    final page = draft;
    draft = newDraft();
    page.dispose();
    await tester.pump();
    expect(stored, [12]);
    expect(unsaved.hasUnwritten, isFalse);
  });

  testMac('a window that hides leaves it as it is', (tester) async {
    await pump(tester);
    await type(tester, '12');
    await unsaved.flushAll();
    await tester.pump();
    expect(stored, isEmpty);
    expect(field, findsOneWidget);
  });

  testMac('a quit has to ask while the page has no values to store it in', (
    tester,
  ) async {
    await pump(tester);
    await type(tester, '12');
    canStore = false;
    await unsaved.flushAll(isQuit: true);
    await tester.pump();
    expect(stored, isEmpty);
    expect(unsaved.hasUnwritten, isTrue);
    expect(field, findsOneWidget);

    await tester.enterText(field, '7');
    expect(unsaved.hasUnwritten, isFalse, reason: 'it is the one there was');
  });

  for (final (what, x, caret) in [('before', 4.0, 0), ('after', -4.0, 2)]) {
    testMac('a press in its box $what the number places the caret', (
      tester,
    ) async {
      await pump(tester, value: 12);
      final box = tester.getRect(value);
      await tester.tap(value);
      await tester.pump();
      await tester.tapAt(
        Offset(x > 0 ? box.left + x : box.right + x, box.top + 1),
      );
      await tester.pump();

      expect(stored, isEmpty);
      expect(
        tester.widget<TextField>(field).controller!.selection,
        isA<TextSelection>()
            .having((s) => s.isCollapsed, 'collapsed', isTrue)
            .having((s) => s.baseOffset, 'caret', caret),
      );
      expect(
        tester.widget<TextField>(field).focusNode!.hasPrimaryFocus,
        isTrue,
      );
    });
  }

  testMac('a quit has it stored, and waits until it is', (tester) async {
    await pump(tester);
    expect(unsaved.hasUnwritten, isFalse);
    await type(tester, '12');
    expect(unsaved.hasUnwritten, isTrue);

    storing = Completer();
    var isFlushed = false;
    unawaited(unsaved.flushAll(isQuit: true).then((_) => isFlushed = true));
    await tester.pump();
    expect(isFlushed, isFalse);

    storing!.complete();
    await tester.pump();
    expect(isFlushed, isTrue);
    expect(stored, [12]);
    expect(unsaved.hasUnwritten, isFalse);
    expect(field, findsNothing);
  });

  testMac('− and + take a step by a click, and the number typed first', (
    tester,
  ) async {
    await pump(tester);
    await tester.tap(find.byTooltip(l10n.counterAddStep(2)));
    await tester.tap(find.byTooltip(l10n.counterSubtractStep(2)));
    expect(steps, [1, -1]);

    await type(tester, '12');
    await tester.tap(find.byTooltip(l10n.counterAddStep(2)));
    await tester.pump();
    expect(stored, [12]);
    expect(steps, [1, -1, 1]);
  });

  testMac('no part of it is a stop of Tab', (tester) async {
    await pump(tester);
    row.requestFocus();
    await tester.pump();
    expect(row.traversalDescendants, isEmpty);
  });

  testMac('a value that is not read is blank, and nothing counts from it', (
    tester,
  ) async {
    await pump(tester, value: null);
    for (final id in [
      SemanticsIds.counterLess('a'),
      SemanticsIds.counterMore('a'),
      SemanticsIds.counterValue('a'),
    ]) {
      await tester.tap(find.bySemanticsIdentifier(id), warnIfMissed: false);
    }
    asked.value = 'a';
    await tester.pump();

    expect(steps, isEmpty);
    expect(field, findsNothing);
  });

  testMac('only the one that is asked for is typed', (tester) async {
    await pump(tester);
    asked.value = 'b';
    await tester.pump();
    expect(field, findsNothing);
    asked.value = 'a';
    await tester.pump();
    expect(field, findsOneWidget);
  });

  testMac('a screen reader moves the value and types it', (tester) async {
    final handle = tester.ensureSemantics();
    await pump(tester);
    final node = tester.getSemantics(
      find.bySemanticsIdentifier(SemanticsIds.counterValue('a')),
    );
    expect(
      node,
      isSemantics(
        label: 'Sets',
        value: '7',
        increasedValue: '9',
        decreasedValue: '5',
        isSlider: true,
        hasIncreaseAction: true,
        hasDecreaseAction: true,
        hasTapAction: true,
      ),
    );
    final said = find.semantics.byPredicate(
      (node) => node.identifier == SemanticsIds.counterValue('a'),
    );
    tester.semantics
      ..increase(said)
      ..decrease(said);
    expect(steps, [1, -1]);
    tester.semantics.tap(said);
    await tester.pump();
    expect(field, findsOneWidget);
    handle.dispose();
  });

  testMac('+ never moves, and up to 99,999 neither does −', (tester) async {
    Future<(double, double)> places(int value) async {
      await pump(tester, value: value);
      return (
        tester.getTopLeft(find.byIcon(Icons.remove_rounded)).dx,
        tester.getTopLeft(find.byIcon(Icons.add_rounded)).dx,
      );
    }

    final (less, more) = await places(7);
    expect(await places(99999), (less, more));
    final (wideLess, wideMore) = await places(123456789);
    expect(wideMore, more);
    expect(wideLess, lessThan(less));
  });

  testMac('the field stands where the value stood', (tester) async {
    await pump(tester, value: 1234);
    final box = tester.getRect(find.byType(ValueStepper));
    final text = tester.getCenter(find.text('1234'));
    await tester.tap(value);
    await tester.pump();
    expect(tester.getRect(find.byType(ValueStepper)), box);
    // The caret has its room after the number.
    expect(
      tester.getCenter(find.byType(EditableText).last).dx,
      moreOrLessEquals(text.dx, epsilon: 2),
    );
  });

  testMac('at a zoom of 2.0 it grows to its start and is cut nowhere', (
    tester,
  ) async {
    await pump(tester, value: 99999, textScale: 2);
    expect(tester.takeException(), isNull);
    final text = tester.renderObject<RenderBox>(find.text('99999'));
    expect(
      tester.getRect(value).width,
      greaterThanOrEqualTo(text.getMaxIntrinsicWidth(double.infinity)),
    );
    await tester.tap(value);
    await tester.pump();
    expect(tester.takeException(), isNull);
  });
}
