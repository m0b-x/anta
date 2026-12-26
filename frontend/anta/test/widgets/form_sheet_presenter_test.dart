import 'dart:async';
import 'dart:io';

import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:anta/constants/app_colors.dart';
import 'package:anta/constants/app_theme.dart';
import 'package:anta/constants/category_kinds.dart';
import 'package:anta/constants/semantics_ids.dart';
import 'package:anta/l10n/app_localizations.dart';
import 'package:anta/utils/markdown_money_syntax.dart';
import 'package:anta/utils/money_display_config.dart';
import 'package:anta/utils/second_click.dart';
import 'package:anta/widgets/category_kind_sheet.dart';
import 'package:anta/widgets/content_rows.dart';
import 'package:anta/widgets/digest_editor_sheet.dart';
import 'package:anta/widgets/form_rows.dart';
import 'package:anta/widgets/money_detail_sheet.dart';

import '../support/mac_layout_variant.dart';

/// Every sheet of the app opens through `showFormSheet`. On the phone each
/// kind is the bottom sheet its calls opened before the presenter existed,
/// flag for flag; on the Mac every kind is one panel, left through the same
/// guard and confirmed with ⌘↩.
void main() {
  const surface = Size(412, 915);

  /// A page inside a navigator of its own under the app's, as a column of
  /// the shell is, with the button that opens a sheet.
  Future<({_Recorder root, _Recorder nested, _Outcome outcome})> open(
    WidgetTester tester,
    Future<Object?> Function(BuildContext context) show,
  ) async {
    final root = _Recorder();
    final nested = _Recorder();
    final outcome = _Outcome();
    // Drops what an earlier call of the same case left open.
    await tester.pumpWidget(const SizedBox());
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        navigatorObservers: [root],
        home: Navigator(
          observers: [nested],
          onGenerateRoute: (_) => MaterialPageRoute<void>(
            builder: (context) => Scaffold(
              body: Center(
                child: TextButton(
                  onPressed: () async {
                    outcome.result = await show(context);
                    outcome.returned = true;
                  },
                  child: const Text('open'),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    return (root: root, nested: nested, outcome: outcome);
  }

  Future<({_Recorder root, _Recorder nested, _Outcome outcome})> openKind(
    WidgetTester tester,
    FormSheetKind kind, {
    double contentHeight = 120,
  }) => open(
    tester,
    (context) => showFormSheet<String>(
      context,
      kind: kind,
      builder: (_) => SizedBox(key: _content, height: contentHeight),
    ),
  );

  /// [key] with ⌘ held. Returns whether the app took it.
  Future<bool> pressCommand(WidgetTester tester, LogicalKeyboardKey key) async {
    await tester.sendKeyDownEvent(LogicalKeyboardKey.metaLeft);
    final handled = await tester.sendKeyEvent(key);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.metaLeft);
    await tester.pumpAndSettle();
    return handled;
  }

  test('no file but the presenter opens a bottom sheet', () {
    final callers = [
      for (final entity in Directory('lib').listSync(recursive: true))
        if (entity is File &&
            entity.path.endsWith('.dart') &&
            entity.readAsStringSync().contains('showModalBottomSheet'))
          entity.path.replaceAll(r'\', '/'),
    ];
    expect(callers, ['lib/widgets/form_sheet_presenter.dart']);
  });

  // A call's kind is its phone flags: one that changes shows here, and a new
  // sheet adds itself to its kind.
  test('how many calls open each kind', () {
    final kinds = {for (final kind in FormSheetKind.values) kind.name: 0};
    final call = RegExp(r'\bkind:\s*FormSheetKind\.(\w+)');
    for (final entity in Directory('lib').listSync(recursive: true)) {
      if (entity is! File || !entity.path.endsWith('.dart')) continue;
      for (final match in call.allMatches(entity.readAsStringSync())) {
        kinds.update(match.group(1)!, (count) => count + 1);
      }
    }
    expect(kinds, {
      'subSheet': 36,
      'filler': 7,
      'form': 8,
      'contentForm': 2,
      'olderRounded': 3,
      'olderSafe': 1,
      'olderTall': 2,
      'olderPlain': 4,
    });
  });

  group('on the phone', () {
    final ground = AppTheme.light().colorScheme.pageGround;
    const languageShape = RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
    );
    const olderShape = RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
    );

    // The patterns as `docs/macos-program-survey.md`, area 2 §1, counted
    // them; a null is a flag the calls never passed.
    final patterns = <FormSheetKind, _Flags>{
      FormSheetKind.subSheet: (
        scrollControlled: true,
        safeArea: true,
        handle: false,
        drag: true,
        ground: ground,
        elevation: null,
        shape: languageShape,
      ),
      FormSheetKind.filler: (
        scrollControlled: true,
        safeArea: true,
        handle: false,
        drag: true,
        ground: ground,
        elevation: null,
        shape: languageShape,
      ),
      FormSheetKind.form: (
        scrollControlled: true,
        safeArea: false,
        handle: false,
        drag: false,
        ground: Colors.transparent,
        elevation: 0,
        shape: null,
      ),
      FormSheetKind.contentForm: (
        scrollControlled: true,
        safeArea: true,
        handle: false,
        drag: false,
        ground: Colors.transparent,
        elevation: 0,
        shape: null,
      ),
      FormSheetKind.olderRounded: (
        scrollControlled: true,
        safeArea: true,
        handle: null,
        drag: true,
        ground: null,
        elevation: null,
        shape: olderShape,
      ),
      FormSheetKind.olderSafe: (
        scrollControlled: true,
        safeArea: true,
        handle: null,
        drag: true,
        ground: null,
        elevation: null,
        shape: null,
      ),
      FormSheetKind.olderTall: (
        scrollControlled: true,
        safeArea: false,
        handle: null,
        drag: true,
        ground: null,
        elevation: null,
        shape: null,
      ),
      FormSheetKind.olderPlain: (
        scrollControlled: false,
        safeArea: false,
        handle: null,
        drag: true,
        ground: null,
        elevation: null,
        shape: null,
      ),
    };

    for (final kind in FormSheetKind.values) {
      testWidgets('${kind.name}: the route has the flags its calls had', (
        tester,
      ) async {
        final opened = await openKind(tester, kind);

        // The nearest navigator, which is what a call without
        // `useRootNavigator` reached.
        expect(opened.root.popups, isEmpty);
        final route =
            opened.nested.popups.single as ModalBottomSheetRoute<String>;
        expect((
          scrollControlled: route.isScrollControlled,
          safeArea: route.useSafeArea,
          handle: route.showDragHandle,
          drag: route.enableDrag,
          ground: route.backgroundColor,
          elevation: route.elevation,
          shape: route.shape,
        ), patterns[kind]);
        expect(route.isDismissible, isTrue);
        expect(route.constraints, isNull);
        expect(route.clipBehavior, isNull);
        // Material's own dim: no call passed a colour.
        expect(
          route.barrierColor.toARGB32(),
          AppTheme.light().colorScheme.scrim.withValues(alpha: 0.32).toARGB32(),
        );
      });
    }

    for (final kind in [FormSheetKind.filler, FormSheetKind.form]) {
      testWidgets('${kind.name}: 0.92 of the screen whatever it holds', (
        tester,
      ) async {
        tester.view
          ..devicePixelRatio = 1
          ..physicalSize = surface;
        addTearDown(tester.view.reset);
        await openKind(tester, kind);
        expect(
          tester.getSize(find.byKey(_content)).height,
          closeTo(surface.height * 0.92, 0.01),
        );
      });
    }

    for (final kind in [FormSheetKind.subSheet, FormSheetKind.contentForm]) {
      testWidgets('${kind.name}: as tall as its content, up to 0.92', (
        tester,
      ) async {
        tester.view
          ..devicePixelRatio = 1
          ..physicalSize = surface;
        addTearDown(tester.view.reset);
        await openKind(tester, kind);
        expect(tester.getSize(find.byKey(_content)).height, 120);

        await openKind(tester, kind, contentHeight: 5000);
        expect(
          tester.getSize(find.byKey(_content)).height,
          closeTo(surface.height * 0.92, 0.01),
        );
      });
    }

    testWidgets('a hardware keyboard\'s ⌘↩ saves nothing', (tester) async {
      final opened = await open(tester, DigestEditorSheet.show);
      await pressCommand(tester, LogicalKeyboardKey.enter);

      expect(find.byType(DigestEditorSheet), findsOneWidget);
      expect(opened.outcome.returned, isFalse);
    });
  });

  group('on the Mac', () {
    // Late: the finder may only be made while a test runs.
    late final card = find.bySemanticsIdentifier(SemanticsIds.panel);

    for (final kind in FormSheetKind.values) {
      testWidgets('${kind.name}: a panel on the root navigator', (
        tester,
      ) async {
        final opened = await openKind(tester, kind);

        expect(opened.nested.popups, isEmpty);
        expect(opened.root.popups.single, isA<FormPanelRoute<String>>());
        expect(find.byType(BottomSheet), findsNothing);
        final fills =
            kind == FormSheetKind.filler || kind == FormSheetKind.form;
        expect(
          tester.getRect(card),
          Rect.fromLTWH(400, 56, 480, fills ? 720 : 120),
        );
        final material = tester.widget<Material>(
          find
              .ancestor(
                of: find.byKey(_content),
                matching: find.byType(Material),
              )
              .first,
        );
        expect(
          (material.shape! as RoundedRectangleBorder).borderRadius,
          BorderRadius.circular(16),
        );
        expect(material.clipBehavior, Clip.antiAlias);
      }, variant: const MacLayoutVariant());
    }

    testWidgets('the card has the ground and the edge of the theme it was '
        'opened under', (tester) async {
      final dark = AppTheme.dark();
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light(),
          home: Theme(
            data: dark,
            child: Builder(
              builder: (context) => TextButton(
                onPressed: () => showFormSheet<void>(
                  context,
                  kind: FormSheetKind.subSheet,
                  builder: (_) => const SizedBox(key: _content, height: 120),
                ),
                child: const Text('open'),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();

      final material = tester.widget<Material>(
        find
            .ancestor(of: find.byKey(_content), matching: find.byType(Material))
            .first,
      );
      expect(material.color, dark.colorScheme.pageGround);
      expect(material.color, isNot(AppTheme.light().colorScheme.pageGround));
      expect(
        (material.shape! as RoundedRectangleBorder).side,
        BorderSide(color: dark.colorScheme.outlineVariant),
      );
      expect(material.borderOnForeground, isTrue);
    }, variant: const MacLayoutVariant());

    testWidgets('the smallest window still holds a full panel', (tester) async {
      await openKind(tester, FormSheetKind.subSheet, contentHeight: 5000);
      expect(tester.getRect(card), const Rect.fromLTWH(110, 56, 480, 400));
    }, variant: const MacLayoutVariant(surface: Size(700, 480)));

    testWidgets('the window behind is dimmed, hidden from a screen reader and '
        'closes the panel', (tester) async {
      final semantics = tester.ensureSemantics();
      final opened = await openKind(tester, FormSheetKind.subSheet);

      expect(
        opened.root.popups.single.barrierColor,
        AppTheme.light().colorScheme.scrim.withValues(alpha: 0.32),
      );
      expect(find.semantics.byLabel('open'), findsNothing);
      final barrier = find.semantics.byPredicate(
        (node) =>
            node.getSemanticsData().identifier == SemanticsIds.panelBarrier,
      );
      expect(barrier, findsOne);

      tester.semantics.tap(barrier);
      await tester.pumpAndSettle();
      expect(card, findsNothing);
      expect(opened.outcome.returned, isTrue);
      expect(opened.outcome.result, isNull);
      semantics.dispose();
    }, variant: const MacLayoutVariant());

    testWidgets('a tall sheet scrolls inside the panel, under a header with no '
        'handle strip', (tester) async {
      await open(
        tester,
        (context) =>
            CategoryKindSheet.show(context, selected: CategoryKind.routine),
      );
      final panel = tester.getRect(card);
      expect(panel.height, 720);
      expect(tester.getSize(find.byType(FormSheetHandle)).height, 0);
      expect(tester.getTopLeft(find.byType(FormSheetHeader)).dy, panel.top);

      final last = find.bySemanticsIdentifier(
        SemanticsIds.categoryKind(CategoryKind.custom.name),
      );
      expect(tester.getRect(last).bottom, greaterThan(panel.bottom));
      await tester.sendEventToBinding(
        PointerScrollEvent(
          position: panel.center,
          scrollDelta: const Offset(0, 5000),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.getRect(last).bottom, lessThanOrEqualTo(panel.bottom));
      expect(tester.getRect(card), panel);
    }, variant: const MacLayoutVariant());

    testWidgets('a draggable sheet is a fixed box a trackpad only scrolls', (
      tester,
    ) async {
      await open(
        tester,
        (context) => MoneyDetailSheet.show(
          context,
          entries: MarkdownMoneySyntax.collectEntries(
            lineCount: 60,
            lineAt: (_) => r'$+ 10 entry',
            isInert: (_) => false,
          ).entries,
          tappedKind: MoneyLineKind.total,
          config: const MoneyDisplayConfig(enabled: true),
        ),
      );
      final panel = tester.getRect(card);
      expect(panel.height, closeTo(720 * 0.85, 0.01));

      final trackpad = await tester.createGesture(
        kind: PointerDeviceKind.trackpad,
      );
      await trackpad.panZoomStart(panel.center);
      await trackpad.panZoomUpdate(panel.center, pan: const Offset(0, -200));
      await tester.pump();
      await trackpad.panZoomEnd();
      await tester.pumpAndSettle();
      expect(tester.getRect(card), panel);
      expect(
        tester
            .state<ScrollableState>(find.byType(Scrollable).last)
            .position
            .pixels,
        greaterThan(0),
      );
    }, variant: const MacLayoutVariant());

    testWidgets('a row action sheet has no pill', (tester) async {
      await open(
        tester,
        (context) => showRowActionSheet(
          context,
          title: 'Legs',
          actions: [
            RowAction(icon: Icons.edit, label: 'Rename', onSelected: () {}),
          ],
        ),
      );
      expect(
        tester.getTopLeft(find.text('Legs')).dy,
        lessThan(tester.getRect(card).top + 12),
      );
    }, variant: const MacLayoutVariant());

    group('a guarded form', () {
      Finder byId(String id) => find.bySemanticsIdentifier(id);

      Future<_Outcome> openForm(WidgetTester tester) async =>
          (await open(tester, DigestEditorSheet.show)).outcome;

      Future<void> press(WidgetTester tester, LogicalKeyboardKey key) async {
        await tester.sendKeyEvent(key);
        await tester.pumpAndSettle();
      }

      Future<bool> pressCommandEnter(WidgetTester tester) =>
          pressCommand(tester, LogicalKeyboardKey.enter);

      /// Opens a bare frame over whatever is in front; [onSave] is its
      /// Save.
      Future<void> pushFrame(WidgetTester tester, VoidCallback onSave) async {
        unawaited(
          showFormSheet<void>(
            tester.element(find.text('open')),
            kind: FormSheetKind.form,
            builder: (_) => FormSheetFrame(
              chrome: const FormSheetHandle(),
              body: const [],
              onLeave: () async {},
              isClean: () => true,
              onDismiss: () {},
              primaryAction: () => onSave,
            ),
          ),
        );
        await tester.pumpAndSettle();
      }

      Future<void> popFront(WidgetTester tester) async {
        tester.state<NavigatorState>(find.byType(Navigator).first).pop();
        await tester.pumpAndSettle();
      }

      Future<void> typeName(WidgetTester tester) async {
        await tester.enterText(
          find.descendant(
            of: byId(SemanticsIds.digestName),
            matching: find.byType(EditableText),
          ),
          'Week',
        );
        await tester.pumpAndSettle();
      }

      /// What AppKit sends for Esc while a text field has the keyboard: a
      /// selector, not a key the shortcuts see.
      Future<void> cancelOperation(WidgetTester tester) async {
        await tester.binding.defaultBinaryMessenger.handlePlatformMessage(
          SystemChannels.textInput.name,
          SystemChannels.textInput.codec.encodeMethodCall(
            const MethodCall('TextInputClient.performSelectors', [
              -1,
              ['cancelOperation:'],
            ]),
          ),
          (_) {},
        );
        await tester.pumpAndSettle();
      }

      testWidgets('clean, Esc leaves without a question', (tester) async {
        final outcome = await openForm(tester);
        expect(card, findsOneWidget);
        await press(tester, LogicalKeyboardKey.escape);

        expect(byId(SemanticsIds.unsavedDialog), findsNothing);
        expect(card, findsNothing);
        expect(outcome.returned, isTrue);
        expect(outcome.result, isNull);
      }, variant: const MacLayoutVariant());

      testWidgets('dirty, Esc asks: keep editing stays, discard leaves', (
        tester,
      ) async {
        final outcome = await openForm(tester);
        await typeName(tester);

        await cancelOperation(tester);
        expect(byId(SemanticsIds.unsavedDialog), findsOneWidget);
        await tester.tap(byId(SemanticsIds.unsavedKeepEditing));
        await tester.pumpAndSettle();
        expect(card, findsOneWidget);
        expect(find.text('Week'), findsOneWidget);
        expect(outcome.returned, isFalse);

        FocusManager.instance.primaryFocus?.unfocus();
        await tester.pumpAndSettle();
        await press(tester, LogicalKeyboardKey.escape);
        await tester.tap(byId(SemanticsIds.unsavedDiscard));
        await tester.pumpAndSettle();
        expect(card, findsNothing);
        expect(outcome.returned, isTrue);
        expect(outcome.result, isNull);
      }, variant: const MacLayoutVariant());

      testWidgets('dirty, a click beside the panel asks too', (tester) async {
        final outcome = await openForm(tester);
        await typeName(tester);
        // Beside the panel, and inside a bottom sheet as tall as the form.
        expect(tester.getRect(card).left, greaterThan(20));
        await tester.tapAt(const Offset(20, 400));
        await tester.pumpAndSettle();

        expect(byId(SemanticsIds.unsavedDialog), findsOneWidget);
        expect(outcome.returned, isFalse);
      }, variant: const MacLayoutVariant());

      testWidgets('⌘ with the numpad\'s Enter saves too', (tester) async {
        final outcome = await openForm(tester);
        await pressCommand(tester, LogicalKeyboardKey.numpadEnter);

        expect(card, findsNothing);
        expect(outcome.result, isA<DigestEditorResult>());
      }, variant: const MacLayoutVariant());

      testWidgets('of two stacked forms ⌘↩ saves the front one', (
        tester,
      ) async {
        var back = 0;
        var front = 0;
        await openKind(tester, FormSheetKind.subSheet);
        await popFront(tester);
        await pushFrame(tester, () => back++);
        await pushFrame(tester, () => front++);

        await pressCommandEnter(tester);
        expect((back, front), (0, 1));
        await popFront(tester);
        await pressCommandEnter(tester);
        expect((back, front), (1, 1));
      }, variant: const MacLayoutVariant());

      testWidgets('⌘↩ is nobody\'s again once the form has gone', (
        tester,
      ) async {
        var saved = 0;
        await openKind(tester, FormSheetKind.subSheet);
        await popFront(tester);
        await pushFrame(tester, () => saved++);
        expect(await pressCommandEnter(tester), isTrue);
        expect(saved, 1);

        await popFront(tester);
        expect(find.byType(FormSheetFrame), findsNothing);
        expect(await pressCommandEnter(tester), isFalse);
        expect(saved, 1);
      }, variant: const MacLayoutVariant());

      testWidgets('⌘↩ saves, with no field focused', (tester) async {
        final outcome = await openForm(tester);
        await pressCommandEnter(tester);

        expect(card, findsNothing);
        expect(outcome.result, isA<DigestEditorResult>());
      }, variant: const MacLayoutVariant());

      testWidgets('⌘↩ saves from a text field, and Enter alone does not', (
        tester,
      ) async {
        final outcome = await openForm(tester);
        await typeName(tester);
        await press(tester, LogicalKeyboardKey.enter);
        expect(outcome.returned, isFalse);

        await pressCommandEnter(tester);
        expect(outcome.result, isA<DigestEditorResult>());
      }, variant: const MacLayoutVariant());

      testWidgets('⌘↩ does nothing under the discard question', (tester) async {
        final outcome = await openForm(tester);
        await typeName(tester);
        await cancelOperation(tester);
        await pressCommandEnter(tester);

        expect(byId(SemanticsIds.unsavedDialog), findsOneWidget);
        expect(outcome.returned, isFalse);

        // The form still listens: only the question held it back.
        await tester.tap(byId(SemanticsIds.unsavedKeepEditing));
        await tester.pumpAndSettle();
        await pressCommandEnter(tester);
        expect(outcome.result, isA<DigestEditorResult>());
      }, variant: const MacLayoutVariant());

      testWidgets('⌘↩ does nothing while Save is held', (tester) async {
        var saved = 0;
        final ready = ValueNotifier<bool>(false);
        addTearDown(ready.dispose);
        await open(
          tester,
          (context) => showFormSheet<void>(
            context,
            kind: FormSheetKind.form,
            builder: (_) => FormSheetFrame(
              chrome: const FormSheetHandle(),
              body: const [],
              onLeave: () async {},
              isClean: () => true,
              onDismiss: () {},
              // Read at the keystroke: nothing rebuilds the frame here.
              primaryAction: () => ready.value ? () => saved++ : null,
            ),
          ),
        );
        await pressCommandEnter(tester);
        expect(saved, 0);
        ready.value = true;
        await pressCommandEnter(tester);
        expect(saved, 1);
      }, variant: const MacLayoutVariant());

      testWidgets('its header does not drag it', (tester) async {
        await openForm(tester);
        final panel = tester.getRect(card);
        await tester.fling(
          find.byType(FormSheetHeader),
          const Offset(0, 400),
          2000,
        );
        await tester.pumpAndSettle();
        expect(tester.getRect(card), panel);
        expect(byId(SemanticsIds.digestSheetClose), findsOneWidget);
      }, variant: const MacLayoutVariant());
    });

    group('the clicks that open it', () {
      const at = Offset(640, 400);
      const between = Duration(milliseconds: 100);

      late int pressed;

      /// A page whose whole width opens a panel, by a click or by ⏎, with
      /// [content] in it, or a row that fills it.
      Future<void> mount(WidgetTester tester, {Widget? content}) async {
        // The shell's part, for there is none here.
        SecondClick.instance.listen();
        addTearDown(SecondClick.instance.stopListening);
        pressed = 0;
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: Builder(
                builder: (context) => TextButton(
                  autofocus: true,
                  onPressed: () => showFormSheet<void>(
                    context,
                    kind: FormSheetKind.subSheet,
                    builder: (_) =>
                        content ??
                        InkWell(
                          onTap: () => pressed++,
                          child: const SizedBox(key: _content, height: 600),
                        ),
                  ),
                  child: const SizedBox.expand(),
                ),
              ),
            ),
          ),
        );
        await tester.pump();
      }

      /// One click at [at] with the test's own time.
      Future<void> click(
        WidgetTester tester, {
        Offset at = at,
        PointerDeviceKind kind = PointerDeviceKind.mouse,
      }) async {
        final time = Duration(
          microseconds: tester.binding.clock.now().microsecondsSinceEpoch,
        );
        final gesture = await tester.createGesture(kind: kind);
        await gesture.down(at, timeStamp: time);
        await gesture.up(timeStamp: time);
        if (kind == PointerDeviceKind.mouse) await gesture.removePointer();
      }

      /// The first click and the frame that puts the panel's route in, then a
      /// little time for the hand to come down again.
      Future<void> open(WidgetTester tester) async {
        await click(tester);
        await tester.pump();
        await tester.pump(between);
        expect(card, findsOneWidget);
      }

      for (final (name, height) in [
        ('a row', 600.0),
        ('the ground beside a low card', 120.0),
      ]) {
        testWidgets('the second of the pair does nothing on $name, nor does a '
            'third', (tester) async {
          await mount(
            tester,
            content: InkWell(
              onTap: () => pressed++,
              child: SizedBox(key: _content, height: height),
            ),
          );
          await open(tester);
          for (var i = 0; i < 2; i++) {
            await click(tester);
            await tester.pump(between);
          }
          await tester.pumpAndSettle();
          expect(card, findsOneWidget);
          expect(pressed, 0);
        }, variant: const MacLayoutVariant());
      }

      testWidgets('one that comes after them acts', (tester) async {
        await mount(tester);
        await open(tester);
        await click(tester);
        await tester.pump(kDoubleTapTimeout + between);
        await click(tester);
        await tester.pump();
        expect(pressed, 1);
      }, variant: const MacLayoutVariant());

      testWidgets('one elsewhere acts at once: on a row, on the ground', (
        tester,
      ) async {
        await mount(tester);
        await open(tester);
        await click(tester, at: at + const Offset(40, 0));
        await tester.pump(between);
        expect(pressed, 1);
        await click(tester, at: const Offset(40, 400));
        await tester.pumpAndSettle();
        expect(card, findsNothing);
      }, variant: const MacLayoutVariant());

      testWidgets('a pair in a panel that stands presses twice', (
        tester,
      ) async {
        await mount(tester);
        await open(tester);
        await tester.pump(const Duration(seconds: 1));
        await click(tester);
        await tester.pump(between);
        await click(tester);
        await tester.pump();
        expect(pressed, 2);
      }, variant: const MacLayoutVariant());

      testWidgets('a click a tenth of a second after a key opened it acts', (
        tester,
      ) async {
        await mount(tester);
        await tester.sendKeyEvent(LogicalKeyboardKey.enter);
        await tester.pump();
        await tester.pump(between);
        expect(card, findsOneWidget);
        await click(tester);
        await tester.pump();
        expect(pressed, 1);
      }, variant: const MacLayoutVariant());

      testWidgets('the second leaves the keys with the field that has them', (
        tester,
      ) async {
        await mount(
          tester,
          content: const Material(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [TextField(autofocus: true), SizedBox(height: 500)],
            ),
          ),
        );
        await open(tester);
        final focused = FocusManager.instance.primaryFocus;
        expect(
          focused?.context?.findAncestorWidgetOfExactType<TextField>(),
          isNotNull,
        );
        await click(tester);
        await tester.pump();
        expect(FocusManager.instance.primaryFocus, focused);
      }, variant: const MacLayoutVariant());

      testWidgets('two taps of a finger are not one of them', (tester) async {
        await mount(tester);
        await click(tester, kind: PointerDeviceKind.touch);
        await tester.pump();
        await tester.pump(between);
        await click(tester, kind: PointerDeviceKind.touch);
        await tester.pump();
        expect(pressed, 1);
      }, variant: const MacLayoutVariant());
    });
  });
}

const Key _content = ValueKey<String>('content');

typedef _Flags = ({
  bool scrollControlled,
  bool safeArea,
  bool? handle,
  bool drag,
  Color? ground,
  double? elevation,
  ShapeBorder? shape,
});

class _Outcome {
  Object? result;
  bool returned = false;
}

/// The popup routes one navigator was given, in order.
class _Recorder extends NavigatorObserver {
  final List<PopupRoute<dynamic>> popups = [];

  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) {
    if (route is PopupRoute) popups.add(route);
  }
}
