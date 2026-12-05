// The SDK's own Material library is what the scope exists to serve.
// ignore: deprecated_member_use
import 'package:flutter/material.dart' as sdk;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:anta/constants/app_theme.dart';
import 'package:anta/widgets/legacy_material_scope.dart';

/// `LegacyMaterialScope` stands between the app's Material (`material_ui`)
/// and a dependency still built on the SDK's copy. Two promises are pinned:
/// the SDK's widgets find what they look up, in the app's colours, and the
/// app's own widgets under the scope see exactly what they saw above it.
void main() {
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

  for (final theme in [AppTheme.light(), AppTheme.dark()]) {
    testWidgets('the SDK theme under the scope is the app\'s '
        '${theme.brightness.name} one where the calendar reads it', (
      tester,
    ) async {
      late ThemeData app;
      late sdk.ThemeData seen;
      await pumpUnder(
        tester,
        theme: theme,
        child: Builder(
          builder: (context) {
            app = Theme.of(context);
            seen = sdk.Theme.of(context);
            return const SizedBox.shrink();
          },
        ),
      );

      expect(seen.brightness, app.brightness);
      expect(seen.platform, app.platform);
      expect(seen.colorScheme.primary, app.colorScheme.primary);
      expect(seen.splashColor, app.splashColor);
      expect(seen.highlightColor, app.highlightColor);
      expect(seen.hoverColor, app.hoverColor);
      expect(seen.focusColor, app.focusColor);
    });
  }

  testWidgets('the app\'s own widgets inherit the same defaults under the '
      'scope as above it', (tester) async {
    late DefaultTextStyle textAbove, textUnder;
    late IconThemeData iconsAbove, iconsUnder;
    late DefaultSelectionStyle selectionAbove, selectionUnder;
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.dark(),
        home: Scaffold(
          body: DefaultTextStyle.merge(
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
            child: IconTheme.merge(
              data: const IconThemeData(size: 17, color: Color(0xFF123456)),
              child: Builder(
                builder: (above) {
                  textAbove = DefaultTextStyle.of(above);
                  iconsAbove = IconTheme.of(above);
                  selectionAbove = DefaultSelectionStyle.of(above);
                  return LegacyMaterialScope(
                    child: Builder(
                      builder: (under) {
                        textUnder = DefaultTextStyle.of(under);
                        iconsUnder = IconTheme.of(under);
                        selectionUnder = DefaultSelectionStyle.of(under);
                        return const SizedBox.shrink();
                      },
                    ),
                  );
                },
              ),
            ),
          ),
        ),
      ),
    );

    expect(textUnder.style, textAbove.style);
    expect(textUnder.maxLines, 2);
    expect(textUnder.overflow, TextOverflow.ellipsis);
    expect(textUnder.textAlign, TextAlign.center);
    expect(textUnder.softWrap, textAbove.softWrap);
    expect(textUnder.textWidthBasis, textAbove.textWidthBasis);
    expect(textUnder.textHeightBehavior, textAbove.textHeightBehavior);
    expect(iconsUnder, iconsAbove);
    expect(iconsUnder.size, 17);
    expect(selectionUnder.cursorColor, selectionAbove.cursorColor);
    expect(selectionUnder.selectionColor, selectionAbove.selectionColor);
  });

  testWidgets('a rebuild under an unchanged theme maps nothing again', (
    tester,
  ) async {
    final seen = <sdk.ThemeData>[];
    late StateSetter rebuild;
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: Scaffold(
          body: StatefulBuilder(
            builder: (context, setState) {
              rebuild = setState;
              return LegacyMaterialScope(
                child: Builder(
                  builder: (under) {
                    seen.add(sdk.Theme.of(under));
                    return const SizedBox.shrink();
                  },
                ),
              );
            },
          ),
        ),
      ),
    );
    rebuild(() {});
    await tester.pump();

    expect(seen, hasLength(2));
    expect(identical(seen.first, seen.last), isTrue);
  });
}
