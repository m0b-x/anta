import 'dart:ui' show PointerDeviceKind;

import 'package:flutter/rendering.dart' show RenderParagraph;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:anta/constants/app_theme.dart';
import 'package:anta/constants/semantics_ids.dart';
import 'package:anta/constants/shell_metrics.dart';
import 'package:anta/database/database.dart';
import 'package:anta/l10n/app_localizations.dart';
import 'package:anta/services/settings_service.dart';
import 'package:anta/widgets/form_rows.dart';
import 'package:anta/widgets/icon_picker_sheet.dart';

import '../database/support/db_test_support.dart';
import '../goldens/support/golden_fonts.dart';
import '../support/mac_layout_variant.dart';
import 'support/window_guidelines.dart';

/// The icon picker as the Mac has it: a small window of 320. What it finds is
/// `icon_picker_sheet_test.dart`'s.
void main() {
  late AppDatabase db;

  setUpAll(loadGoldenFonts);

  setUp(() async {
    SettingsService.reset();
    db = await openTestDatabase();
    SettingsService.forTesting(db);
  });

  tearDown(() async {
    SettingsService.reset();
    await db.close();
  });

  Finder byId(String id) => find.bySemanticsIdentifier(id);

  Future<void> open(
    WidgetTester tester, {
    Locale locale = const Locale('en'),
    double zoom = 1,
    bool dark = false,
  }) async {
    final theme = dark ? AppTheme.dark() : AppTheme.light();
    await tester.pumpWidget(
      MaterialApp(
        theme: theme.copyWith(
          textTheme: theme.textTheme.apply(fontFamily: 'Roboto'),
        ),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        locale: locale,
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(
            context,
          ).copyWith(textScaler: TextScaler.linear(zoom)),
          child: child!,
        ),
        home: Scaffold(
          body: Align(
            alignment: Alignment.topLeft,
            child: SizedBox(
              width: 300,
              child: FormPickerRow(
                label: 'open',
                onOpen: (anchor) => IconPickerSheet.show(
                  anchor,
                  anchor: anchor,
                  tint: theme.colorScheme.primary,
                  initialKey: 'event',
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'), kind: PointerDeviceKind.mouse);
    await tester.pumpAndSettle();
    expect(
      tester.getSize(byId(SemanticsIds.popover)).width,
      ShellMetrics.popoverWidth,
    );
  }

  for (final locale in AppLocalizations.supportedLocales) {
    testWidgets('its hint is whole at 2.0 in ${locale.languageCode}, and the '
        'row stays as it is typed in', (tester) async {
      useMacLayout(tester);
      await open(tester, locale: locale, zoom: 2);
      final hint = tester.renderObject<RenderParagraph>(
        find.descendant(
          of: find.text(lookupAppLocalizations(locale).searchIcons),
          matching: find.byType(RichText),
        ),
      );
      expect(hint.didExceedMaxLines, isFalse);
      expect(hint.textScaler.scale(1), 1.34);
      final row = tester.getRect(find.byType(FormSearchRow));
      await tester.enterText(find.byType(TextField), 'ball');
      await tester.pumpAndSettle();
      expect(tester.getRect(find.byType(FormSearchRow)), row);
    });
  }

  for (final dark in [false, true]) {
    for (final zoom in const [1.0, 2.0]) {
      testWidgets('meets the guidelines at $zoom, ${dark ? 'dark' : 'light'}', (
        tester,
      ) async {
        useMacLayout(tester);
        await open(tester, dark: dark, zoom: zoom);
        await expectMeetsGuidelines(tester);
      });
    }
  }
}
