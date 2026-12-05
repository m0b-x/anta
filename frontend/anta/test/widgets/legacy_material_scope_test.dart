// The SDK's own Material library is what the scope exists to serve.
// ignore: deprecated_member_use
import 'package:flutter/material.dart' as sdk;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:table_calendar/table_calendar.dart';

import 'package:anta/constants/app_theme.dart';
import 'package:anta/widgets/legacy_material_scope.dart';

/// `LegacyMaterialScope` stands between the app's Material (`material_ui`)
/// and a dependency still built on the SDK's copy. Two promises are pinned:
/// the SDK's widgets find what they look up, in the app's colours, and the
/// app's own widgets under the scope see exactly what they saw above it.
///
/// The values handed in are ones no default produces, so a mapping or a
/// hand-down that was dropped cannot pass by coincidence.
void main() {
  const oddSplash = Color(0x33A1B2C3);
  const oddHighlight = Color(0x44B2C3D4);
  const oddHover = Color(0x55C3D4E5);
  const oddFocus = Color(0x66D4E5F6);

  Future<void> pumpUnder(
    WidgetTester tester, {
    required ThemeData theme,
    required Widget child,
    bool scoped = true,
  }) {
    return tester.pumpWidget(
      MaterialApp(
        theme: theme,
        home: Scaffold(
          body: scoped ? LegacyMaterialScope(child: child) : child,
        ),
      ),
    );
  }

  testWidgets('an SDK InkWell builds and takes a tap under the scope', (
    tester,
  ) async {
    var taps = 0;
    await pumpUnder(
      tester,
      theme: AppTheme.light(),
      child: sdk.InkWell(
        onTap: () => taps++,
        child: const SizedBox(width: 48, height: 48),
      ),
    );

    expect(tester.takeException(), isNull);
    await tester.tap(find.byType(sdk.InkWell));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(taps, 1);
  });

  testWidgets('without the scope the same InkWell finds no Material', (
    tester,
  ) async {
    await pumpUnder(
      tester,
      theme: AppTheme.light(),
      scoped: false,
      child: sdk.InkWell(
        onTap: () {},
        child: const SizedBox(width: 48, height: 48),
      ),
    );

    // The day this stops throwing, the two libraries see each other and the
    // scope has nothing left to do.
    expect(tester.takeException(), isFlutterError);
  });

  for (final platform in [TargetPlatform.android, TargetPlatform.macOS]) {
    testWidgets('the calendar package\'s header builds and pages under the '
        'scope on ${platform.name}', (tester) async {
      final pages = <DateTime>[];
      await pumpUnder(
        tester,
        theme: AppTheme.light().copyWith(platform: platform),
        child: TableCalendar<void>(
          firstDay: DateTime.utc(2026, 1, 1),
          lastDay: DateTime.utc(2026, 12, 31),
          focusedDay: DateTime.utc(2026, 6, 15),
          headerStyle: const HeaderStyle(formatButtonVisible: false),
          onPageChanged: pages.add,
        ),
      );
      expect(tester.takeException(), isNull);

      // The package picks its button by the SDK theme's platform, so which
      // one stands here is the mapped platform arriving.
      final cupertino = find.byWidgetPredicate(
        (widget) => widget.runtimeType.toString() == 'CupertinoButton',
      );
      if (platform == TargetPlatform.macOS) {
        expect(cupertino, findsNWidgets(2));
        expect(find.byType(sdk.InkWell), findsNothing);
      } else {
        expect(find.byType(sdk.InkWell), findsNWidgets(2));
        expect(cupertino, findsNothing);
      }

      await tester.tap(find.byIcon(Icons.chevron_right));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(pages, hasLength(1));
      expect(pages.single.month, 7);
    });
  }

  testWidgets('the SDK theme under the scope carries what the calendar\'s '
      'buttons read from the app\'s', (tester) async {
    final theme = AppTheme.dark().copyWith(
      platform: TargetPlatform.macOS,
      splashColor: oddSplash,
      highlightColor: oddHighlight,
      hoverColor: oddHover,
      focusColor: oddFocus,
    );
    late sdk.ThemeData seen;
    await pumpUnder(
      tester,
      theme: theme,
      child: Builder(
        builder: (context) {
          seen = sdk.Theme.of(context);
          return const SizedBox.shrink();
        },
      ),
    );

    expect(seen.brightness, Brightness.dark);
    expect(seen.platform, TargetPlatform.macOS);
    expect(seen.colorScheme.primary, theme.colorScheme.primary);
    expect(
      seen.colorScheme.primary,
      isNot(sdk.ThemeData().colorScheme.primary),
    );
    expect(seen.splashColor, oddSplash);
    expect(seen.highlightColor, oddHighlight);
    expect(seen.hoverColor, oddHover);
    expect(seen.focusColor, oddFocus);
  });

  testWidgets('a theme switched over a standing scope reaches the SDK theme', (
    tester,
  ) async {
    late Brightness seen;
    final child = Builder(
      builder: (context) {
        seen = sdk.Theme.of(context).brightness;
        return const SizedBox.shrink();
      },
    );

    await pumpUnder(tester, theme: AppTheme.light(), child: child);
    expect(seen, Brightness.light);

    await pumpUnder(tester, theme: AppTheme.dark(), child: child);
    await tester.pumpAndSettle();
    expect(seen, Brightness.dark);

    await pumpUnder(tester, theme: AppTheme.light(), child: child);
    await tester.pumpAndSettle();
    expect(seen, Brightness.light);
  });

  testWidgets('the app\'s own widgets inherit the same defaults under the '
      'scope as above it', (tester) async {
    const oddText = TextStyle(
      fontSize: 13,
      letterSpacing: 0.7,
      color: Color(0xFF0A1B2C),
    );
    const oddCursor = Color(0xFF1B2C3D);
    const oddSelection = Color(0x802C3D4E);
    late DefaultTextStyle textUnder;
    late IconThemeData iconsUnder;
    late DefaultSelectionStyle selectionUnder;
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.dark(),
        home: Scaffold(
          body: DefaultSelectionStyle(
            cursorColor: oddCursor,
            selectionColor: oddSelection,
            mouseCursor: SystemMouseCursors.text,
            child: DefaultTextStyle(
              style: oddText,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              softWrap: false,
              child: IconTheme(
                data: const IconThemeData(size: 17, color: Color(0xFF123456)),
                child: LegacyMaterialScope(
                  child: Builder(
                    builder: (under) {
                      textUnder = DefaultTextStyle.of(under);
                      iconsUnder = IconTheme.of(under);
                      selectionUnder = DefaultSelectionStyle.of(under);
                      return const SizedBox.shrink();
                    },
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );

    expect(textUnder.style, oddText);
    expect(textUnder.maxLines, 2);
    expect(textUnder.overflow, TextOverflow.ellipsis);
    expect(textUnder.textAlign, TextAlign.center);
    expect(textUnder.softWrap, isFalse);
    expect(iconsUnder.size, 17);
    expect(iconsUnder.color, const Color(0xFF123456));
    expect(selectionUnder.cursorColor, oddCursor);
    expect(selectionUnder.selectionColor, oddSelection);
    expect(selectionUnder.mouseCursor, SystemMouseCursors.text);
  });

  testWidgets('one app theme is mapped once, for every scope and rebuild', (
    tester,
  ) async {
    final seen = <sdk.ThemeData>[];
    Widget probe() => LegacyMaterialScope(
      child: Builder(
        builder: (under) {
          seen.add(sdk.Theme.of(under));
          return const SizedBox.shrink();
        },
      ),
    );
    late StateSetter rebuild;
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: Scaffold(
          body: StatefulBuilder(
            builder: (context, setState) {
              rebuild = setState;
              return Column(children: [probe(), probe()]);
            },
          ),
        ),
      ),
    );
    rebuild(() {});
    await tester.pump();

    expect(seen, hasLength(4));
    expect(seen.every((theme) => identical(theme, seen.first)), isTrue);
  });
}
