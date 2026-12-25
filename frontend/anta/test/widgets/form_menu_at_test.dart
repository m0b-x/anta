import 'dart:ui' show SemanticsRole;

import 'package:material_ui/material_ui.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:anta/constants/app_theme.dart';
import 'package:anta/l10n/app_localizations.dart';
import 'package:anta/widgets/form_menu_item.dart';

import '../support/mac_layout_variant.dart';

/// `showFormMenu` at a point: a corner of the menu is at the pointer and the
/// whole of it inside the window. The menu is measured by its surface, once
/// it has opened.
void main() {
  const window = Size(1280, 800);
  const margin = 8.0;

  int? picked;
  var closed = false;

  Future<Rect> openAt(
    WidgetTester tester,
    Offset at, {
    int items = 3,
    bool isChoice = false,
  }) async {
    picked = null;
    closed = false;
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: Builder(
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
                      FormMenuItem(value: i, label: 'Item $i'),
                  ],
                );
                closed = true;
              },
              child: const Text('open'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    return tester.getRect(
      find
          .ancestor(of: find.text('Item 0'), matching: find.byType(Material))
          .first,
    );
  }

  testWidgets('opens down and to the right of the point, at the Mac\'s row '
      'height and width', (tester) async {
    useMacLayout(tester);
    const at = Offset(300, 200);
    final menu = await openAt(tester, at);

    expect(menu.topLeft, at);
    expect(menu.size, const Size(208, 3 * 28 + 12));
  });

  testWidgets('hangs from its other corner near the right and the bottom '
      'edge', (tester) async {
    useMacLayout(tester);
    const at = Offset(1270, 790);
    final menu = await openAt(tester, at);

    expect(menu.bottom, at.dy);
    expect(menu.right, at.dx);
  });

  testWidgets('keeps the margin where the point is on the edge itself', (
    tester,
  ) async {
    useMacLayout(tester);
    final menu = await openAt(tester, window.bottomRight(Offset.zero));

    expect(menu.right, window.width - margin);
    expect(menu.bottom, window.height - margin);
  });

  testWidgets('is moved inside where neither side of the point has the room', (
    tester,
  ) async {
    useMacLayout(tester, surface: const Size(700, 480));
    final menu = await openAt(tester, const Offset(300, 240), items: 14);

    expect(menu.left, 300);
    expect(menu.top, greaterThanOrEqualTo(margin));
    expect(menu.bottom, 480 - margin);
  });

  testWidgets('stays at its point when the window is resized', (tester) async {
    useMacLayout(tester);
    const at = Offset(300, 200);
    await openAt(tester, at);
    tester.view.physicalSize = const Size(1200, 700);
    await tester.pumpAndSettle();

    expect(
      tester.getTopLeft(
        find
            .ancestor(of: find.text('Item 0'), matching: find.byType(Material))
            .first,
      ),
      at,
    );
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
}
