import 'dart:ui' show SemanticsRole;

import 'package:material_ui/material_ui.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:anta/constants/app_theme.dart';
import 'package:anta/constants/shell_metrics.dart';
import 'package:anta/l10n/app_localizations.dart';
import 'package:anta/widgets/form_menu_item.dart';

import '../support/mac_layout_variant.dart';

/// `showFormMenu` at a point: a corner of the menu is at the pointer and the
/// whole of it inside the window, by the size it really has. The menu is
/// measured by its surface, once it has opened. One opened against a control
/// stands clear of it at every text zoom.
void main() {
  const window = Size(1280, 800);
  const margin = 8.0;

  int? picked;
  var closed = false;

  Finder surface() => find
      .ancestor(of: find.byType(PopupMenuItem<int>), matching: _menuMaterial)
      .first;

  Future<Rect> openAt(
    WidgetTester tester,
    Offset at, {
    int items = 3,
    String label = 'Item',
    bool isChoice = false,
    double textScale = 1,
    TextDirection textDirection = TextDirection.ltr,
    String? caption,
  }) async {
    picked = null;
    closed = false;
    await tester.pumpWidget(
      MaterialApp(
        key: UniqueKey(),
        theme: AppTheme.light(),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(
            context,
          ).copyWith(textScaler: TextScaler.linear(textScale)),
          child: Directionality(textDirection: textDirection, child: child!),
        ),
        home: Scaffold(
          body: Center(
            child: Builder(
              builder: (context) => TextButton(
                onPressed: () async {
                  picked = await showFormMenu<int>(
                    context,
                    at: at,
                    isChoice: isChoice,
                    selected: null,
                    menuWidth: AppTheme.menuWidth,
                    items: [
                      for (var i = 0; i < items; i++)
                        FormMenuItem(
                          value: i,
                          label: '$label $i',
                          caption: caption,
                        ),
                    ],
                  );
                  closed = true;
                },
                child: const Text('open'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    return tester.getRect(
      isChoice
          ? find
                .ancestor(
                  of: find.text('$label 0'),
                  matching: find.byType(Material),
                )
                .first
          : surface(),
    );
  }

  void expectInside(Rect menu, Size window) {
    expect(menu.left, greaterThanOrEqualTo(margin));
    expect(menu.top, greaterThanOrEqualTo(margin));
    expect(menu.right, lessThanOrEqualTo(window.width - margin));
    expect(menu.bottom, lessThanOrEqualTo(window.height - margin));
  }

  /// A second click at [at] would pick nothing: asked of the hit test, which
  /// is what the click goes by.
  void expectNoItemUnder(WidgetTester tester, Offset at) {
    final result = tester.hitTestOnBinding(at);
    final items = {
      for (final element in find.byType(PopupMenuItem<int>).evaluate())
        element.renderObject,
    };
    expect(items, isNotEmpty);
    expect(
      result.path.map((entry) => entry.target).where(items.contains),
      isEmpty,
      reason: 'an item lies under the pointer at $at',
    );
  }

  testWidgets('opens down and to the right of the point, at the Mac\'s row '
      'height and width', (tester) async {
    useMacLayout(tester);
    const at = Offset(300, 200);
    final menu = await openAt(tester, at);

    expect(menu.topLeft, at);
    expect(menu.size, const Size(208, 3 * 28 + 12));
    expectNoItemUnder(tester, at);
  });

  testWidgets('an item with a caption is as high as the menu\'s side is chosen '
      'by', (tester) async {
    useMacLayout(tester);
    for (final isChoice in [false, true]) {
      final menu = await openAt(
        tester,
        const Offset(300, 200),
        isChoice: isChoice,
        caption: 'What it does',
      );
      expect(menu.height, 3 * 50 + 12, reason: 'isChoice: $isChoice');
    }
  });

  // 208 fits to the right of this point, where the 280 a menu may grow to
  // would not.
  testWidgets('opens to the right as long as its own width fits', (
    tester,
  ) async {
    useMacLayout(tester);
    const at = Offset(1050, 200);
    expect((await openAt(tester, at)).topLeft, at);
  });

  // The label wraps at the 280 cap, and at 2.0 a line is taller than a row:
  // both outgrow any estimate of a one-line row at scale 1.
  const wrapping = 'Move this to another folder of the list';
  for (final (name, label, textScale) in [
    ('one line', 'Item', 1.0),
    ('a wrapped label', wrapping, 1.0),
    ('text at 2.0', 'Move it there', 2.0),
    ('a wrapped label at 2.0', wrapping, 2.0),
  ]) {
    for (final (where, at, corner) in <(String, Offset, Offset Function(Rect))>[
      ('the left edge', const Offset(20, 260), (menu) => menu.topLeft),
      ('the right edge', const Offset(1260, 260), (menu) => menu.topRight),
      ('the top edge', const Offset(600, 20), (menu) => menu.topLeft),
      ('the bottom edge', const Offset(600, 780), (menu) => menu.bottomLeft),
      ('the top left corner', const Offset(20, 20), (menu) => menu.topLeft),
      ('the top right corner', const Offset(1260, 20), (menu) => menu.topRight),
      (
        'the bottom left corner',
        const Offset(20, 780),
        (menu) => menu.bottomLeft,
      ),
      (
        'the bottom right corner',
        const Offset(1260, 780),
        (menu) => menu.bottomRight,
      ),
    ]) {
      testWidgets('near $where has its corner at the point and no item under '
          'it ($name)', (tester) async {
        useMacLayout(tester);
        final menu = await openAt(
          tester,
          at,
          label: label,
          textScale: textScale,
        );

        expect(corner(menu), at);
        expectInside(menu, window);
        expectNoItemUnder(tester, at);
        if (name != 'one line') {
          expect(
            menu.height,
            greaterThan(3 * 28 + 12),
            reason: 'the menu outgrows an estimate, so the case can fail',
          );
        }
      });
    }
  }

  testWidgets('keeps the margin where the point is on the edge itself', (
    tester,
  ) async {
    useMacLayout(tester);
    final low = await openAt(tester, window.bottomRight(Offset.zero));
    expect(low.bottomRight, const Offset(1280 - margin, 800 - margin));

    final high = await openAt(tester, Offset.zero);
    expect(high.topLeft, const Offset(margin, margin));
  });

  for (final (side, at, edge) in <(String, Offset, double Function(Rect))>[
    ('right', const Offset(300, 240), (menu) => menu.left),
    ('left', const Offset(600, 240), (menu) => menu.right),
  ]) {
    testWidgets('stands beside the point, on its $side, where neither above '
        'nor below it has the room', (tester) async {
      useMacLayout(tester, surface: const Size(700, 480));
      final menu = await openAt(tester, at, items: 14);

      expect(menu.height, 14 * 28 + 12);
      expect(menu.bottom, 480 - margin);
      expect((edge(menu) - at.dx).abs(), ShellMetrics.menuPointerGap);
      expectNoItemUnder(tester, at);
    });
  }

  testWidgets('taller than the window, it is the window\'s height and its '
      'rows scroll', (tester) async {
    useMacLayout(tester, surface: const Size(700, 240));
    const at = Offset(300, 100);
    final menu = await openAt(tester, at, items: 14);

    expect((menu.top, menu.bottom), (margin, 240 - margin));
    expectNoItemUnder(tester, at);

    await tester.scrollUntilVisible(
      find.text('Item 13'),
      60,
      scrollable: find.descendant(
        of: surface(),
        matching: find.byType(Scrollable),
      ),
    );
    await tester.tap(find.text('Item 13'));
    await tester.pumpAndSettle();
    expect(picked, 13);
  });

  testWidgets('wider than the window too, it stays inside', (tester) async {
    useMacLayout(tester, surface: const Size(180, 160));
    final menu = await openAt(tester, const Offset(90, 80), items: 14);

    expect(menu, const Rect.fromLTRB(margin, margin, 172, 152));
    expect(tester.takeException(), isNull);
  });

  testWidgets('opens to the left of the point where the text runs from the '
      'right, and to its right at the left edge', (tester) async {
    useMacLayout(tester);
    const at = Offset(600, 200);
    final menu = await openAt(tester, at, textDirection: TextDirection.rtl);
    expect(menu.topRight, at);
    expectNoItemUnder(tester, at);

    const edge = Offset(20, 200);
    final flipped = await openAt(
      tester,
      edge,
      textDirection: TextDirection.rtl,
    );
    expect(flipped.topLeft, edge);
  });

  testWidgets('stays at its point when the window is resized', (tester) async {
    useMacLayout(tester);
    const at = Offset(300, 200);
    await openAt(tester, at);
    tester.view.physicalSize = const Size(1200, 700);
    await tester.pumpAndSettle();

    expect(tester.getTopLeft(surface()), at);
  });

  testWidgets('Esc, a click outside and a right-click outside each close it '
      'with no answer', (tester) async {
    useMacLayout(tester);
    for (final close in [
      () => tester.sendKeyEvent(LogicalKeyboardKey.escape),
      () => tester.tapAt(const Offset(900, 600)),
      () => tester.tapAt(
        const Offset(900, 600),
        buttons: kSecondaryButton,
        kind: PointerDeviceKind.mouse,
      ),
    ]) {
      await openAt(tester, const Offset(300, 200));
      expect(closed, isFalse);
      await close();
      await tester.pumpAndSettle();
      expect(find.text('Item 0'), findsNothing);
      expect(closed, isTrue);
      expect(picked, isNull);
    }
  });

  testWidgets('a command is a menu item, a choice one of a group', (
    tester,
  ) async {
    useMacLayout(tester);
    final semantics = tester.ensureSemantics();
    SemanticsRole role() =>
        tester.getSemantics(find.text('Item 1')).getSemanticsData().role;

    await openAt(tester, const Offset(300, 200));
    expect(role(), SemanticsRole.menuItem);
    await tester.tap(find.text('Item 1'));
    await tester.pumpAndSettle();
    expect(picked, 1);

    await openAt(tester, const Offset(300, 200), isChoice: true);
    expect(role(), SemanticsRole.menuItemRadio);
    semantics.dispose();
  });

  group('against a control', () {
    /// Opens five items from a control whose bottom edge is [room] above the
    /// window's, and answers the rects of the control and of the menu.
    Future<(Rect, Rect)> openWith(
      WidgetTester tester, {
      required double room,
      required double textScale,
      String? caption,
    }) async {
      await tester.pumpWidget(
        MaterialApp(
          key: UniqueKey(),
          theme: AppTheme.light(),
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(
              context,
            ).copyWith(textScaler: TextScaler.linear(textScale)),
            child: child!,
          ),
          home: Scaffold(
            body: Stack(
              children: [
                Positioned(
                  left: 300,
                  bottom: room,
                  width: 200,
                  height: 28,
                  child: Builder(
                    builder: (context) => TextButton(
                      onPressed: () => showFormMenu<int>(
                        context,
                        isChoice: false,
                        selected: null,
                        menuWidth: AppTheme.menuWidth,
                        items: [
                          for (var i = 0; i < 5; i++)
                            FormMenuItem(
                              value: i,
                              label: 'Item $i',
                              caption: caption,
                            ),
                        ],
                      ),
                      child: const Text('open'),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
      return (
        tester.getRect(find.byType(TextButton)),
        tester.getRect(surface()),
      );
    }

    for (final textScale in [1.0, 1.3, 1.5, 2.0]) {
      testWidgets('it stands on it where it does not fit below it, at '
          '$textScale', (tester) async {
        useMacLayout(tester);
        // A caption's line is drawn to the next whole point, five times.
        for (final (caption, within) in [(null, 0.5), ('Why', 2.5)]) {
          final (control, menu) = await openWith(
            tester,
            room: 60,
            textScale: textScale,
            caption: caption,
          );
          expect(
            menu.bottom,
            moreOrLessEquals(control.top, epsilon: within),
            reason: 'caption: $caption',
          );
        }
      });
    }

    testWidgets('it fits below it by the height it has at 2.0', (tester) async {
      useMacLayout(tester);
      // The room five rows and the menu's padding take at 1.0, and a little.
      const room = 5 * 28 + 12 + 8.0;
      final (above, hanging) = await openWith(tester, room: room, textScale: 1);
      expect(hanging.top, above.bottom);
      final (control, menu) = await openWith(tester, room: room, textScale: 2);
      expect(menu.bottom, moreOrLessEquals(control.top, epsilon: 0.5));
    });
  });
}

/// The menu's own surface: an item brings no opaque [Material] of its own.
final Finder _menuMaterial = find.byWidgetPredicate(
  (widget) => widget is Material && widget.elevation == AppTheme.menuElevation,
);
