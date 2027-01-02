import 'dart:async';
import 'dart:io';

import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:anta/constants/app_bar_metrics.dart';
import 'package:anta/constants/app_colors.dart';
import 'package:anta/constants/app_theme.dart';
import 'package:anta/constants/category_kinds.dart';
import 'package:anta/constants/semantics_ids.dart';
import 'package:anta/constants/shell_metrics.dart';
import 'package:anta/l10n/app_localizations.dart';
import 'package:anta/services/mac_window.dart';
import 'package:anta/utils/markdown_money_syntax.dart';
import 'package:anta/utils/money_display_config.dart';
import 'package:anta/widgets/category_kind_sheet.dart';
import 'package:anta/widgets/content_rows.dart';
import 'package:anta/widgets/digest_editor_sheet.dart';
import 'package:anta/widgets/form_rows.dart';
import 'package:anta/widgets/money_detail_sheet.dart';
import 'package:anta/widgets/second_click_area.dart';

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
  // sheet adds itself to its kind. One with a kind of its own on the Mac is
  // counted by the phone's, and named with the Mac's below.
  test('how many calls open each kind', () {
    final kinds = {for (final kind in FormSheetKind.values) kind.name: 0};
    final onTheMac = <String, List<String>>{};
    final call = RegExp(
      r'\bkind:\s*'
      r'(?:MacLayout\.active\s*\?\s*FormSheetKind\.(\w+)\s*:\s*)?'
      r'FormSheetKind\.(\w+)',
    );
    for (final entity in Directory('lib').listSync(recursive: true)) {
      if (entity is! File || !entity.path.endsWith('.dart')) continue;
      for (final match in call.allMatches(entity.readAsStringSync())) {
        kinds.update(match.group(2)!, (count) => count + 1);
        if (match.group(1) case final macs?) {
          onTheMac
              .putIfAbsent(entity.path.replaceAll(r'\', '/'), () => [])
              .add(macs);
        }
      }
    }
    expect(kinds, {
      'subSheet': 37,
      'filler': 7,
      'form': 8,
      'contentForm': 2,
      'olderRounded': 3,
      'olderSafe': 1,
      'olderTall': 2,
      'olderPlain': 4,
    });
    expect(onTheMac, {
      'lib/widgets/digest_editor_sheet.dart': ['contentForm'],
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

  group("a popover's place", () {
    const window = Size(1280, 800);
    const size = Size(320, 300);

    test('is after its anchor, a gap away and a little higher', () {
      expect(
        placeFormPopover(
          window: window,
          anchor: const Rect.fromLTWH(300, 200, 100, 18),
          size: size,
        ),
        const Rect.fromLTWH(408, 180, 320, 300),
      );
    });

    test('is before it from where 336 is not free after it', () {
      Rect at(double right) => placeFormPopover(
        window: window,
        anchor: Rect.fromLTRB(right - 100, 200, right, 218),
        size: size,
      );
      expect(at(1280 - 336).left, 1280 - 336 + 8);
      expect(at(1280 - 335).right, 1280 - 335 - 100 - 8);
    });

    test('covers a part of an anchor that has neither side, on the one with '
        'more room, the start one for a tie', () {
      Rect at(double left, double right) => placeFormPopover(
        window: const Size(700, 480),
        anchor: Rect.fromLTRB(left, 100, right, 140),
        size: size,
      );
      expect(at(200, 500).left, 8);
      expect(at(200, 510).left, 8);
      expect(at(190, 500).left, 700 - 8 - 320);
      expect(at(0, 700).left, 8);
    });

    test('keeps 8 from the top and the bottom', () {
      Rect at(double top, {double height = 300}) => placeFormPopover(
        window: window,
        anchor: Rect.fromLTWH(300, top, 100, 18),
        size: Size(320, height),
      );
      expect(at(10).top, 8);
      expect(at(512).top, 492);
      expect(at(513).top, 492);
      expect(at(780).bottom, 792);
      expect(at(400, height: 784), const Rect.fromLTWH(408, 8, 320, 784));
    });

    test('keeps the top it has while its content grows, and moves up only at '
        'the margin', () {
      Rect at(double height, double top) => placeFormPopover(
        window: window,
        anchor: const Rect.fromLTWH(300, 200, 100, 18),
        size: Size(320, height),
        top: top,
      );
      expect(at(400, 180).top, 180);
      expect(at(612, 180).top, 180);
      expect(at(700, 180).top, 92);
      expect(at(300, 92).top, 92);
    });

    test('is in the window for an anchor that no longer is', () {
      for (final (anchor, place) in const [
        (Rect.fromLTWH(1900, 200, 100, 18), Rect.fromLTWH(852, 180, 320, 300)),
        (Rect.fromLTWH(-400, 200, 100, 18), Rect.fromLTWH(108, 180, 320, 300)),
        (Rect.fromLTWH(300, 2000, 100, 18), Rect.fromLTWH(408, 492, 320, 300)),
      ]) {
        expect(
          placeFormPopover(window: window, anchor: anchor, size: size),
          place,
        );
      }
    });

    test('of a row in a panel covers the end of a panel that leaves no room, '
        'whose labels are at the start', () {
      Rect at(double width) => placeFormPopover(
        window: Size(width, 800),
        anchor: Rect.fromLTWH((width - 480) / 2, 200, 480, 44),
        size: size,
        isInPanel: true,
      );
      expect(at(1280), const Rect.fromLTWH(888, 180, 320, 300));
      expect(at(1152).left, 824);
      expect(at(1151).left, 1151 - 8 - 320);
      expect(at(700).left, 372);
    });

    group('below its anchor', () {
      Rect at(
        Rect anchor, {
        double height = 300,
        double? top,
        double buttonsEnd = 0,
      }) => placeFormPopover(
        window: window,
        anchor: anchor,
        size: Size(320, height),
        side: FormPopoverSide.below,
        top: top,
        buttonsEnd: buttonsEnd,
      );

      test('starts where that does, 8 under it', () {
        expect(
          at(const Rect.fromLTWH(300, 12, 28, 28)),
          const Rect.fromLTWH(300, 48, 320, 300),
        );
      });

      test('ends where that does from where it would pass the window', () {
        expect(at(const Rect.fromLTWH(952, 12, 28, 28)).left, 952);
        expect(at(const Rect.fromLTWH(953, 12, 28, 28)).right, 981);
        expect(at(const Rect.fromLTWH(1250, 12, 28, 28)).right, 1272);
        expect(at(const Rect.fromLTWH(2, 12, 28, 28)).left, 8);
      });

      test('never covers it, whatever its height, and has the room that is '
          'left', () {
        const anchor = Rect.fromLTWH(300, 500, 28, 28.4);
        expect(
          highestFormPopover(
            window: window,
            anchor: anchor,
            buttonsEnd: 0,
            side: FormPopoverSide.below,
          ),
          537,
        );
        expect(at(anchor, height: 255).bottom, 792);
        expect(at(anchor, height: 700).top, 537);
      });

      test('moves up over one that leaves no room for a header and a row', () {
        final least = FormMetrics.headerHeight + FormMetrics.rowMinHeight;
        double topAt(double room) => at(
          Rect.fromLTRB(300, 700, 328, 800 - 8 - 8 - room),
          height: 300,
        ).top;
        expect(topAt(least), 800 - 8 - least);
        expect(topAt(least - 1), 492);
        // One that fits all the same is left under it.
        expect(
          at(const Rect.fromLTRB(300, 700, 328, 724), height: 60).top,
          732,
        );
      });

      test('hangs under the title bar\'s own button beside the window\'s', () {
        expect(at(const Rect.fromLTWH(60, 12, 28, 28), buttonsEnd: 79).top, 48);
      });
    });

    test('is under the title bar only where it reaches in under the window\'s '
        'own buttons', () {
      const small = Size(700, 480);
      final underBar = 8 + AppBarMetrics.toolbarHeight;
      for (final (anchorLeft, buttonsEnd, highest) in [
        (405.0, 79.0, underBar),
        (407.0, 79.0, 8.0),
        (405.0, 0.0, 8.0),
      ]) {
        final anchor = Rect.fromLTRB(anchorLeft, 40, 692, 100);
        expect(
          highestFormPopover(
            window: small,
            anchor: anchor,
            buttonsEnd: buttonsEnd,
          ),
          highest,
        );
        final place = placeFormPopover(
          window: small,
          anchor: anchor,
          size: Size(320, 480 - 8 - highest),
          buttonsEnd: buttonsEnd,
        );
        expect(place.left, anchorLeft - 8 - 320);
        expect(place.top, highest);
      }
    });
  });

  group('beside what was clicked', () {
    late final popover = find.bySemanticsIdentifier(SemanticsIds.popover);
    late final panel = find.bySemanticsIdentifier(SemanticsIds.panel);

    /// Presses a small button at [at] that opens a sheet of [kind] beside
    /// itself, showing [content], and is there while [isHere] says so. [looks]
    /// are the looks it was built with, and [others] those of an anchor beside
    /// it that opens nothing. It is pressed by [device], by Return without one.
    Future<_Outcome> openBeside(
      WidgetTester tester, {
      FormSheetKind kind = FormSheetKind.subSheet,
      Offset at = const Offset(100, 200),
      Widget content = const SizedBox(key: _content, height: 120),
      bool isStill = false,
      bool isDark = false,
      PointerDeviceKind? device = PointerDeviceKind.touch,
      ValueNotifier<bool>? isHere,
      List<bool>? looks,
      List<bool>? others,
    }) async {
      final outcome = _Outcome();
      await tester.pumpWidget(
        MaterialApp(
          theme: isDark ? AppTheme.dark() : AppTheme.light(),
          navigatorObservers: [SecondClickArea.routes],
          builder: (context, child) => SecondClickArea(
            child: MediaQuery(
              data: MediaQuery.of(context).copyWith(disableAnimations: isStill),
              child: child!,
            ),
          ),
          home: Scaffold(
            body: ValueListenableBuilder<bool>(
              valueListenable: isHere ?? ValueNotifier(true),
              builder: (context, isHere, _) => Stack(
                children: [
                  if (isHere)
                    Positioned(
                      left: at.dx,
                      top: at.dy,
                      width: 100,
                      height: 20,
                      child: FormSheetAnchor(
                        builder: (anchor, isOpen) {
                          looks?.add(isOpen);
                          return InkWell(
                            onTap: () async {
                              outcome.result = await showFormSheet<Object?>(
                                context,
                                kind: kind,
                                anchor: anchor,
                                builder: (_) => content,
                              );
                              outcome.returned = true;
                            },
                            child: const Text('beside'),
                          );
                        },
                      ),
                    ),
                  if (others != null)
                    Positioned.fill(
                      child: FormSheetAnchor(
                        builder: (_, isOpen) {
                          others.add(isOpen);
                          return const SizedBox.shrink();
                        },
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      );
      if (device != null) {
        await tester.tap(find.text('beside'), kind: device);
      } else {
        Focus.of(tester.element(find.text('beside'))).requestFocus();
        await tester.pump();
        await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      }
      await tester.pumpAndSettle();
      return outcome;
    }

    /// A header's ✕ and one button more.
    Widget controls({FocusNode? first}) => Row(
      children: [
        IconButton(
          focusNode: first,
          onPressed: () {},
          icon: const Icon(Icons.close),
        ),
        TextButton(onPressed: () {}, child: const Text('Edit')),
      ],
    );

    for (final kind in FormSheetKind.values) {
      final isPopover =
          kind == FormSheetKind.subSheet || kind == FormSheetKind.filler;
      testWidgets('${kind.name}: ${isPopover ? 'a popover' : 'a panel'}', (
        tester,
      ) async {
        await openBeside(tester, kind: kind);
        expect(popover, isPopover ? findsOneWidget : findsNothing);
        expect(panel, isPopover ? findsNothing : findsOneWidget);
        if (!isPopover) return;
        expect(
          tester.getRect(popover),
          kind == FormSheetKind.filler
              ? const Rect.fromLTWH(208, 180, 320, 464)
              : const Rect.fromLTWH(208, 180, 320, 120),
        );
      }, variant: const MacLayoutVariant());
    }

    testWidgets('the phone knows no anchor', (tester) async {
      await openBeside(tester);
      expect(popover, findsNothing);
      expect(find.byType(BottomSheet), findsOneWidget);
    });

    testWidgets('has the ground, the line, the corners and the shade of its '
        'spec, and dims nothing', (tester) async {
      await openBeside(tester);
      final colors = AppTheme.light().colorScheme;
      final card = tester.widget<Material>(
        find
            .ancestor(of: find.byKey(_content), matching: find.byType(Material))
            .first,
      );
      expect(card.color, colors.pageGround);
      expect(card.elevation, 3);
      expect(
        card.shape,
        RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: BorderSide(color: colors.outlineVariant),
        ),
      );
      expect(
        ModalRoute.of(tester.element(find.byKey(_content)))!.barrierColor,
        isNull,
      );
    }, variant: const MacLayoutVariant());

    testWidgets('is dimmed by a panel over it, which a second over the first '
        'is not', (tester) async {
      await openBeside(tester);
      final colors = AppTheme.light().colorScheme;
      Future<Color?> dimmingOver(Key below, Key content) async {
        unawaited(
          showFormSheet<void>(
            tester.element(find.byKey(below)),
            kind: FormSheetKind.form,
            builder: (_) => SizedBox(key: content, height: 120),
          ),
        );
        await tester.pumpAndSettle();
        return ModalRoute.of(
          tester.element(find.byKey(content)),
        )!.barrierColor;
      }

      const first = ValueKey('first');
      expect(
        await dimmingOver(_content, first),
        colors.scrim.withValues(alpha: ShellMetrics.panelScrimOpacity),
      );
      expect(
        await dimmingOver(first, const ValueKey('second')),
        Colors.transparent,
      );
    }, variant: const MacLayoutVariant());

    testWidgets('fades in, and stands at once under reduced motion', (
      tester,
    ) async {
      for (final isStill in [false, true]) {
        await openBeside(tester, isStill: isStill);
        final route = ModalRoute.of(tester.element(find.byKey(_content)))!;
        expect(
          route.transitionDuration,
          isStill ? Duration.zero : const Duration(milliseconds: 150),
        );
        Navigator.of(tester.element(find.byKey(_content))).pop();
        await tester.pumpAndSettle();
      }
    }, variant: const MacLayoutVariant());

    testWidgets('follows its anchor as the window is resized, and not as the '
        'page moves under it', (tester) async {
      final height = ValueNotifier<double>(120);
      addTearDown(height.dispose);
      await openBeside(
        tester,
        at: const Offset(900, 600),
        content: ValueListenableBuilder(
          valueListenable: height,
          builder: (_, height, _) => SizedBox(height: height),
        ),
      );
      expect(tester.getRect(popover), const Rect.fromLTWH(572, 580, 320, 120));

      height.value = 400;
      await tester.pump();
      expect(tester.getRect(popover), const Rect.fromLTWH(572, 392, 320, 400));
      height.value = 120;
      await tester.pump();
      expect(tester.getRect(popover).top, 392);

      tester.view.physicalSize = const Size(1400, 700);
      await tester.pump();
      expect(tester.getRect(popover), const Rect.fromLTWH(1008, 572, 320, 120));
      // The button is outside this one.
      tester.view.physicalSize = const Size(700, 480);
      await tester.pump();
      expect(tester.getRect(popover), const Rect.fromLTWH(272, 352, 320, 120));
    }, variant: const MacLayoutVariant());

    testWidgets('keeps the last place of an anchor that is gone, also for the '
        'next one it opens', (tester) async {
      final isHere = ValueNotifier<bool>(true);
      addTearDown(isHere.dispose);
      await openBeside(tester, isHere: isHere);
      final anchor = tester.element(find.byType(FormSheetAnchor));
      final place = tester.getRect(popover);
      isHere.value = false;
      await tester.pump();
      expect(tester.getRect(popover), place);
      tester.view.physicalSize = const Size(700, 480);
      await tester.pump();
      expect(tester.getRect(popover), place);

      final page = tester.element(find.byType(Scaffold));
      Navigator.of(page).pop();
      await tester.pumpAndSettle();
      unawaited(
        showFormSheet<void>(
          page,
          kind: FormSheetKind.subSheet,
          anchor: anchor,
          builder: (_) => const SizedBox(height: 120),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.getRect(popover), place);
    }, variant: const MacLayoutVariant());

    testWidgets('one is open at a time: a sheet asked for from inside it is '
        'its step, and one from elsewhere a panel', (tester) async {
      await openBeside(
        tester,
        content: Builder(
          builder: (context) => TextButton(
            onPressed: () => showFormSheet<void>(
              context,
              kind: FormSheetKind.subSheet,
              anchor: context,
              builder: (_) => const SizedBox(height: 60),
            ),
            child: const Text('second'),
          ),
        ),
      );
      await tester.tap(find.text('second'));
      await tester.pumpAndSettle();
      expect(tester.getRect(popover), const Rect.fromLTWH(208, 180, 320, 60));
      expect(panel, findsNothing);

      final elsewhere = tester.element(find.byType(FormSheetAnchor));
      unawaited(
        showFormSheet<void>(
          elsewhere,
          kind: FormSheetKind.subSheet,
          anchor: elsewhere,
          builder: (_) => const SizedBox(height: 60),
        ),
      );
      await tester.pumpAndSettle();
      expect(popover, findsOneWidget);
      expect(panel, findsOneWidget);
    }, variant: const MacLayoutVariant());

    testWidgets('its anchor alone is built again, as it opens and as it '
        'closes', (tester) async {
      final looks = <bool>[];
      final others = <bool>[];
      await openBeside(tester, looks: looks, others: others);
      expect(looks, [false, true]);
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(looks, [false, true, false]);
      expect(others, [false]);
      expect(popover, findsNothing);
    }, variant: const MacLayoutVariant());

    testWidgets('a click beside it and a screen reader on its ground close it, '
        'and ⌘↩ does what its Done does, if it has one', (tester) async {
      final semantics = tester.ensureSemantics();
      final confirmed = await openBeside(
        tester,
        content: Builder(
          builder: (context) => FormPopoverDraft(
            primaryAction: () =>
                () => Navigator.of(context).pop('done'),
            isClean: () => true,
            child: const SizedBox(height: 120),
          ),
        ),
      );
      expect(await pressCommand(tester, LogicalKeyboardKey.enter), isTrue);
      expect(popover, findsNothing);
      expect(confirmed.result, 'done');

      final outcome = await openBeside(tester);
      expect(await pressCommand(tester, LogicalKeyboardKey.enter), isFalse);
      expect(popover, findsOneWidget);
      expect(find.semantics.byLabel('beside'), findsNothing);
      tester.semantics.tap(
        find.semantics.byPredicate(
          (node) =>
              node.getSemanticsData().identifier == SemanticsIds.popoverBarrier,
        ),
      );
      await tester.pumpAndSettle();
      expect(popover, findsNothing);
      expect(outcome.returned, isTrue);
      expect(outcome.result, isNull);

      await tester.tap(find.text('beside'));
      await tester.pumpAndSettle();
      await tester.tapAt(const Offset(1000, 700));
      await tester.pumpAndSettle();
      expect(popover, findsNothing);
      semantics.dispose();
    }, variant: const MacLayoutVariant());

    testWidgets('has the keys on its first control, and gives them back', (
      tester,
    ) async {
      final first = FocusNode();
      addTearDown(first.dispose);
      await openBeside(
        tester,
        content: FormPopoverName(
          title: 'Details',
          child: controls(first: first),
        ),
      );
      expect(first.hasPrimaryFocus, isTrue);
      final name = tester.getSemantics(find.byType(FormPopoverName));
      expect(name.label, 'Details');
      expect(name.flagsCollection.namesRoute, isTrue);

      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      final button = Focus.of(tester.element(find.text('beside')));
      button.requestFocus();
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();
      expect(first.hasPrimaryFocus, isTrue);
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(button.hasPrimaryFocus, isTrue);
    }, variant: const MacLayoutVariant());

    group('its first control', () {
      double lineOf(WidgetTester tester, Type button) =>
          (tester
                      .widget<Material>(
                        find.descendant(
                          of: find.byType(button),
                          matching: find.byType(Material),
                        ),
                      )
                      .shape!
                  as OutlinedBorder)
              .side
              .width;

      testWidgets('shows the keys after a click only once one is pressed', (
        tester,
      ) async {
        final first = FocusNode();
        addTearDown(first.dispose);
        await openBeside(
          tester,
          device: PointerDeviceKind.mouse,
          content: controls(first: first),
        );
        expect(first.hasPrimaryFocus, isTrue);
        expect(lineOf(tester, IconButton), 0);
        final style = IconButtonTheme.of(
          tester.element(find.byType(IconButton)),
        ).style!;
        expect(
          style.overlayColor!.resolve({WidgetState.focused}),
          Colors.transparent,
        );
        expect(
          style.overlayColor!.resolve({
            WidgetState.focused,
            WidgetState.hovered,
          }),
          isNull,
        );

        // As on the way to another app, or to another language.
        for (final silent in [
          LogicalKeyboardKey.metaLeft,
          LogicalKeyboardKey.shiftRight,
          LogicalKeyboardKey.capsLock,
          LogicalKeyboardKey.fn,
        ]) {
          await tester.sendKeyEvent(silent);
          await tester.pump();
          expect(lineOf(tester, IconButton), 0, reason: silent.debugName);
        }

        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await tester.pump();
        expect(lineOf(tester, TextButton), ShellMetrics.focusRingWidth);
        expect(lineOf(tester, IconButton), 0);
        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await tester.pump();
        expect(first.hasPrimaryFocus, isTrue);
        expect(lineOf(tester, IconButton), ShellMetrics.focusRingWidth);
      }, variant: const MacLayoutVariant());

      testWidgets("is a sheet header's ✕, which stands on no tint of its own "
          'until then', (tester) async {
        await openBeside(
          tester,
          device: PointerDeviceKind.mouse,
          content: FormSheetHeader(
            leadingIcon: Icons.close_rounded,
            leadingTooltip: 'Close',
            onLeading: () {},
            title: 'Details',
            trailing: const SizedBox.shrink(),
          ),
        );
        Color? tint(Set<WidgetState> states) => tester
            .widget<InkWell>(
              find.descendant(
                of: find.byType(IconButton),
                matching: find.byType(InkWell),
              ),
            )
            .overlayColor!
            .resolve(states);
        final ink = AppTheme.light().colorScheme.onSurfaceVariant;

        expect(tint({WidgetState.focused}), Colors.transparent);
        expect(
          tint({WidgetState.focused, WidgetState.hovered}),
          isSameColorAs(ink.withValues(alpha: 0.08)),
        );
        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await tester.pump();
        expect(
          tint({WidgetState.focused}),
          isSameColorAs(ink.withValues(alpha: 0.1)),
        );
      }, variant: const MacLayoutVariant());

      testWidgets('shows them at once where a key opened it', (tester) async {
        await openBeside(tester, device: null, content: controls());
        expect(lineOf(tester, IconButton), ShellMetrics.focusRingWidth);
      }, variant: const MacLayoutVariant());

      testWidgets('leaves them to a field that asks for them', (tester) async {
        final field = FocusNode();
        addTearDown(field.dispose);
        await openBeside(
          tester,
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              controls(),
              TextField(focusNode: field, autofocus: true),
            ],
          ),
        );
        expect(field.hasPrimaryFocus, isTrue);
      }, variant: const MacLayoutVariant());
    });

    group('in a window whose own buttons end at 79', () {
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

      testWidgets('a full one that comes in under them starts under the title '
          'bar', (tester) async {
        final underBar = 8 + AppBarMetrics.toolbarHeight;
        for (final (left, top) in [(380.0, underBar), (420.0, 8.0)]) {
          await openBeside(
            tester,
            at: Offset(left, 200),
            content: const SizedBox(height: 5000),
          );
          expect(
            tester.getRect(popover),
            Rect.fromLTRB(left - 8 - 320, top, left - 8, 472),
          );
          await tester.sendKeyEvent(LogicalKeyboardKey.escape);
          await tester.pumpAndSettle();
        }
      }, variant: const MacLayoutVariant(surface: Size(700, 480)));
    });

    testWidgets('in the dark its line is the stronger one', (tester) async {
      await openBeside(tester, isDark: true);
      final card = tester.widget<Material>(
        find
            .ancestor(of: find.byKey(_content), matching: find.byType(Material))
            .first,
      );
      expect(
        (card.shape! as OutlinedBorder).side,
        BorderSide(color: AppTheme.dark().colorScheme.outline),
      );
    }, variant: const MacLayoutVariant());

    testWidgets('its scrollbar ends clear of the corners', (tester) async {
      await openBeside(tester);
      expect(
        ScrollbarTheme.of(tester.element(find.byKey(_content))).mainAxisMargin,
        8,
      );
    }, variant: const MacLayoutVariant());

    for (final (name, height) in [
      ('in its place', 120.0),
      ('taller than it', 200.0),
    ]) {
      testWidgets('the next opens $name while one fades out, and it alone is '
          'told of', (tester) async {
        final looks = <bool>[];
        await openBeside(tester, looks: looks);
        final first = tester.getRect(popover);
        expect(FormPopoverRoute.place.value, first);
        final told = <Rect?>[];
        void tell() => told.add(FormPopoverRoute.place.value);
        FormPopoverRoute.place.addListener(tell);
        addTearDown(() => FormPopoverRoute.place.removeListener(tell));

        await tester.sendKeyEvent(LogicalKeyboardKey.escape);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 50));
        expect(find.byKey(_content), findsOneWidget);
        expect(FormPopoverRoute.isAnyOpen, isFalse);
        expect(told, isEmpty);
        final anchor = tester.element(find.byType(FormSheetAnchor));
        unawaited(
          showFormSheet<void>(
            anchor,
            kind: FormSheetKind.subSheet,
            anchor: anchor,
            builder: (_) => SizedBox(height: height),
          ),
        );
        await tester.pump();
        expect(find.byKey(_content), findsOneWidget);
        tester.view.physicalSize = const Size(1200, 780);
        await tester.pumpAndSettle();
        expect(panel, findsNothing);
        final next = tester.getRect(popover);
        expect(next.topLeft, first.topLeft);
        expect(next.height - first.height, height - 120);
        expect(told, [null, next]);
        expect(FormPopoverRoute.isAnyOpen, isTrue);
        expect(looks, [false, true, false, true]);
      }, variant: const MacLayoutVariant());
    }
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
        expect(
          tester.getRect(card),
          Rect.fromLTWH(400, 56, 480, kind == FormSheetKind.filler ? 720 : 120),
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

      for (final (how, isDouble) in const [
        ('held', false),
        ('pressed again as the form goes', true),
      ]) {
        testWidgets('⌘↩ $how is no key of what lies under the form', (
          tester,
        ) async {
          final under = FocusNode();
          addTearDown(under.dispose);
          final heard = <KeyEvent>[];
          var saved = 0;
          await tester.pumpWidget(
            MaterialApp(
              home: Focus(
                focusNode: under,
                autofocus: true,
                onKeyEvent: (_, event) {
                  heard.add(event);
                  return KeyEventResult.handled;
                },
                child: Builder(
                  builder: (context) => TextButton(
                    onPressed: () => showFormSheet<void>(
                      context,
                      kind: FormSheetKind.form,
                      builder: (sheet) => FormSheetFrame(
                        chrome: const FormSheetHandle(),
                        body: const [],
                        onLeave: () async {},
                        isClean: () => true,
                        onDismiss: () {},
                        primaryAction: () => () {
                          saved++;
                          Navigator.of(sheet).pop();
                        },
                      ),
                    ),
                    child: const Text('open'),
                  ),
                ),
              ),
            ),
          );
          await tester.pump();
          tester.widget<TextButton>(find.byType(TextButton)).onPressed!();
          await tester.pumpAndSettle();
          expect(find.byType(FormSheetFrame), findsOneWidget);

          await tester.sendKeyDownEvent(LogicalKeyboardKey.metaLeft);
          await tester.sendKeyDownEvent(LogicalKeyboardKey.enter);
          await tester.pump(const Duration(milliseconds: 20));
          if (isDouble) {
            await tester.sendKeyUpEvent(LogicalKeyboardKey.enter);
            expect(find.byType(FormSheetFrame), findsOneWidget);
            await tester.sendKeyDownEvent(LogicalKeyboardKey.enter);
          } else {
            await tester.pumpAndSettle();
            expect(find.byType(FormSheetFrame), findsNothing);
            expect(under.hasPrimaryFocus, isTrue);
            for (var repeat = 0; repeat < 3; repeat++) {
              await tester.sendKeyRepeatEvent(LogicalKeyboardKey.enter);
            }
            // Another key is not kept.
            await tester.sendKeyEvent(LogicalKeyboardKey.keyK);
            await tester.sendKeyUpEvent(LogicalKeyboardKey.metaLeft);
            await tester.sendKeyRepeatEvent(LogicalKeyboardKey.enter);
          }
          await tester.pumpAndSettle();
          Iterable<KeyEvent> pressesOf(LogicalKeyboardKey key) => heard.where(
            (event) => event is! KeyUpEvent && event.logicalKey == key,
          );
          expect(saved, 1);
          expect(pressesOf(LogicalKeyboardKey.enter), isEmpty);
          expect(
            pressesOf(LogicalKeyboardKey.keyK),
            hasLength(isDouble ? 0 : 1),
          );

          // Up and down again, it is anybody's.
          await tester.sendKeyUpEvent(LogicalKeyboardKey.enter);
          await tester.sendKeyDownEvent(LogicalKeyboardKey.enter);
          await tester.sendKeyRepeatEvent(LogicalKeyboardKey.enter);
          expect(pressesOf(LogicalKeyboardKey.enter), hasLength(2));
          await tester.sendKeyUpEvent(LogicalKeyboardKey.enter);
          if (isDouble) {
            await tester.sendKeyUpEvent(LogicalKeyboardKey.metaLeft);
          }
        }, variant: const MacLayoutVariant());
      }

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
