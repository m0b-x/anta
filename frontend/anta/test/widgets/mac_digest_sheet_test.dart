import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:anta/constants/app_theme.dart';
import 'package:anta/constants/form_metrics.dart';
import 'package:anta/constants/semantics_ids.dart';
import 'package:anta/constants/shell_metrics.dart';
import 'package:anta/l10n/app_localizations.dart';
import 'package:anta/models/event_digest.dart';
import 'package:anta/widgets/digest_editor_sheet.dart';

import '../goldens/support/golden_fonts.dart';
import '../support/mac_layout_variant.dart';
import 'support/digest_sheet_robot.dart';

/// The digest's form in the Mac's panel: as tall as its rows, hung from a top
/// that stays (`docs/macos-alerts.md`, A12). What the form does is
/// `digest_editor_sheet_test.dart`'s, and a quit over it
/// `form_sheet_quit_test.dart`'s.
void main() {
  // Real glyphs: every case measures.
  setUpAll(() async {
    await loadGoldenFonts();
    await loadMacFontStandIn();
  });

  /// Every row the form has: a stored digest's, with its Delete.
  const monthly = EventDigest(id: 'd1', name: 'Birthdays');

  Finder panel() => find.bySemanticsIdentifier(SemanticsIds.panel);

  Future<List<DigestEditorResult?>> open(
    WidgetTester tester, {
    String language = 'en',
    double zoom = 1,
    Size surface = const Size(1280, 800),
  }) async {
    useMacLayout(tester, surface: surface);
    final results = <DigestEditorResult?>[];
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        locale: Locale(language),
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(
            context,
          ).copyWith(textScaler: TextScaler.linear(zoom)),
          child: child!,
        ),
        home: Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () async => results.add(
                await DigestEditorSheet.show(context, initial: monthly),
              ),
              child: const Text('open'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    return results;
  }

  ScrollPosition scrollOf(WidgetTester tester) => tester
      .state<ScrollableState>(
        find
            .descendant(
              of: find.bySemanticsIdentifier(SemanticsIds.digestSheetBody),
              matching: find.byType(Scrollable),
            )
            .first,
      )
      .position;

  /// What the clicked row and all above it stand on.
  Map<String, Rect> upToEvery(WidgetTester tester) => {
    for (final id in const [
      SemanticsIds.digestSheetClose,
      SemanticsIds.digestSheetSave,
      SemanticsIds.digestName,
      SemanticsIds.digestCategories,
      SemanticsIds.digestShows,
      SemanticsIds.digestCadence,
    ])
      id: tester.getRect(find.bySemanticsIdentifier(id)),
  };

  /// The panel, which ends where its last row does: nothing stands empty
  /// under it, and nothing is left to scroll to.
  Rect whole(WidgetTester tester) {
    final rect = tester.getRect(panel());
    expect(rect.top, ShellMetrics.panelTop);
    expect(rect.height, lessThan(800 - ShellMetrics.panelWindowMargin));
    expect(
      rect.bottom -
          tester
              .getRect(find.bySemanticsIdentifier(SemanticsIds.digestDelete))
              .bottom,
      moreOrLessEquals(FormMetrics.bodyBottom, epsilon: 1),
    );
    expect(scrollOf(tester).maxScrollExtent, 0);
    return rect;
  }

  for (final (language, zoom) in [('en', 1.0), ('de', 1.3), ('ro', 2.0)]) {
    testWidgets('it is as tall as its rows, and On comes and goes at the '
        'bottom alone: $language at $zoom', (tester) async {
      await open(tester, language: language, zoom: zoom);
      final robot = DigestSheetRobot(tester);
      expect(robot.hasAnchor, isTrue);
      final withOn = whole(tester);
      final above = upToEvery(tester);
      final row = robot.rowHeight(SemanticsIds.digestAnchor);

      await robot.pickCadence(DigestCadence.daily);

      expect(robot.hasAnchor, isFalse);
      expect(
        withOn.height - whole(tester).height,
        moreOrLessEquals(row, epsilon: 1),
      );
      expect(upToEvery(tester), above);

      await robot.pickCadence(DigestCadence.weekly);

      expect(whole(tester), withOn);
      expect(upToEvery(tester), above);
    });

    testWidgets('in a window of 480 it ends above the edge and scrolls to its '
        'last row, and as the window grows it ends at that row again: '
        '$language at $zoom', (tester) async {
      await open(
        tester,
        language: language,
        zoom: zoom,
        surface: const Size(700, 480),
      );
      final robot = DigestSheetRobot(tester);
      final rect = tester.getRect(panel());
      expect(rect.top, ShellMetrics.panelTop);
      expect(rect.height, 480 - ShellMetrics.panelWindowMargin);

      await robot.pickCadence(DigestCadence.daily);
      expect(tester.getRect(panel()), rect);

      final delete = find.bySemanticsIdentifier(SemanticsIds.digestDelete);
      await tester.ensureVisible(
        find.text(
          AppLocalizations.of(
            tester.element(find.byType(DigestEditorSheet)),
          )!.digestDelete,
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.getRect(delete).bottom, lessThanOrEqualTo(rect.bottom));

      tester.view.physicalSize = const Size(700, 800);
      await tester.pumpAndSettle();
      whole(tester);
    });
  }

  testWidgets('pin: leaving asks and ⌘↩ saves, as before the form hugged', (
    tester,
  ) async {
    final results = await open(tester);
    final robot = DigestSheetRobot(tester);
    await robot.pickLead(1);

    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(robot.isAskingToDiscard, isTrue);
    await robot.keepEditing();
    expect(results, isEmpty);

    await tester.sendKeyDownEvent(LogicalKeyboardKey.metaLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.metaLeft);
    await tester.pumpAndSettle();
    expect(
      (results.single! as DigestEditorSaved).digest,
      monthly.copyWith(leadDays: 1),
    );
  });
}
