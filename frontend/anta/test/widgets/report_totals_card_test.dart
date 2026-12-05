import 'package:material_ui/material_ui.dart';
import 'package:flutter/rendering.dart' show RenderParagraph;
import 'package:flutter_test/flutter_test.dart';

import 'package:anta/constants/app_theme.dart';
import 'package:anta/constants/semantics_ids.dart';
import 'package:anta/l10n/app_localizations.dart';
import 'package:anta/models/calendar_report.dart';
import 'package:anta/utils/report_labels.dart';
import 'package:anta/widgets/form_rows.dart';
import 'package:anta/widgets/report_totals_card.dart';

import '../goldens/support/golden_fonts.dart';

/// The Totals card's tile ids (S5 §2.5): the page's card keeps
/// `report-tile-*`, a saved view's second card takes `report-view-tile-*`,
/// so the two can share one page.
void main() {
  const tiles = [
    ReportTileValue(tile: ReportTile.events, value: 12),
    ReportTileValue(tile: ReportTile.attended, value: 9, of: 10),
    ReportTileValue(tile: ReportTile.hours, value: 300),
  ];

  Future<void> pump(WidgetTester tester, List<Widget> Function() cards) =>
      tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light(),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          locale: const Locale('en'),
          home: Scaffold(body: ListView(children: cards())),
        ),
      );

  Widget card({String Function(String)? tileIdentifier}) => Builder(
    builder: (context) {
      final labels = ReportLabels(AppLocalizations.of(context)!);
      return tileIdentifier == null
          ? ReportTotalsCard(tiles: tiles, labels: labels)
          : ReportTotalsCard(
              tiles: tiles,
              labels: labels,
              tileIdentifier: tileIdentifier,
            );
    },
  );

  testWidgets('the default ids are the page\'s report-tile-*', (tester) async {
    final handle = tester.ensureSemantics();
    await pump(tester, () => [card()]);
    for (final value in tiles) {
      expect(
        find.bySemanticsIdentifier('report-tile-${value.tile.name}'),
        findsOneWidget,
      );
      expect(
        find.bySemanticsIdentifier(SemanticsIds.reportTile(value.tile.name)),
        findsOneWidget,
      );
    }
    handle.dispose();
  });

  testWidgets('a view\'s card carries report-view-tile-*', (tester) async {
    final handle = tester.ensureSemantics();
    await pump(
      tester,
      () => [card(tileIdentifier: SemanticsIds.reportViewTile)],
    );
    for (final value in tiles) {
      expect(
        find.bySemanticsIdentifier('report-view-tile-${value.tile.name}'),
        findsOneWidget,
      );
      expect(
        find.bySemanticsIdentifier(SemanticsIds.reportTile(value.tile.name)),
        findsNothing,
      );
    }
    handle.dispose();
  });

  testWidgets('two cards in one tree keep every id unique', (tester) async {
    final handle = tester.ensureSemantics();
    await pump(
      tester,
      () => [card(), card(tileIdentifier: SemanticsIds.reportViewTile)],
    );
    for (final value in tiles) {
      expect(
        find.bySemanticsIdentifier(SemanticsIds.reportTile(value.tile.name)),
        findsOneWidget,
      );
      expect(
        find.bySemanticsIdentifier(
          SemanticsIds.reportViewTile(value.tile.name),
        ),
        findsOneWidget,
      );
    }
    handle.dispose();
  });

  // The details' tap (D14, D15): wired, a tile is a button with a chevron
  // ending its label line; unwired, the card is today's read surface.
  group('onTileTap', () {
    setUpAll(loadGoldenFonts);

    const allTiles = [
      ReportTileValue(tile: ReportTile.events, value: 12),
      ReportTileValue(tile: ReportTile.attended, value: 9, of: 10),
      ReportTileValue(tile: ReportTile.missed, value: 1),
      ReportTileValue(tile: ReportTile.hours, value: 300),
      ReportTileValue(tile: ReportTile.tasks, value: 3, of: 4),
    ];

    Future<void> pumpAt(
      WidgetTester tester, {
      void Function(ReportTile tile)? onTileTap,
      bool Function(ReportTile tile)? opensTile,
      String locale = 'en',
      double scale = 1.0,
    }) async {
      tester.view.physicalSize = const Size(360, 780);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light(),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          locale: Locale(locale),
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(
              context,
            ).copyWith(textScaler: TextScaler.linear(scale)),
            child: child!,
          ),
          home: Scaffold(
            body: ListView(
              children: [
                Builder(
                  builder: (context) => ReportTotalsCard(
                    tiles: allTiles,
                    labels: ReportLabels(AppLocalizations.of(context)!),
                    onTileTap: onTileTap,
                    opensTile: opensTile,
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }

    Finder tileOf(ReportTile tile) =>
        find.bySemanticsIdentifier(SemanticsIds.reportTile(tile.name));

    Finder inCard(Type type) => find.descendant(
      of: find.byType(ReportTotalsCard),
      matching: find.byType(type),
    );

    testWidgets('a tap on a tile hands back its tile', (tester) async {
      final tapped = <ReportTile>[];
      await pumpAt(tester, onTileTap: tapped.add);
      for (final value in allTiles) {
        await tester.tap(tileOf(value.tile));
      }
      expect(tapped, [for (final value in allTiles) value.tile]);
    });

    testWidgets('each tile is a button whose ink is the tile', (tester) async {
      final handle = tester.ensureSemantics();
      await pumpAt(tester, onTileTap: (_) {});
      for (final value in allTiles) {
        expect(
          tester.getSemantics(tileOf(value.tile)),
          isSemantics(
            isButton: true,
            hasTapAction: true,
            hint: 'Opens details',
          ),
        );
        final ink = find.descendant(
          of: tileOf(value.tile),
          matching: find.byType(InkWell),
        );
        expect(ink, findsOneWidget);
        expect(tester.getRect(ink), tester.getRect(tileOf(value.tile)));
      }
      expect(inCard(FormChevron), findsNWidgets(allTiles.length));
      handle.dispose();
    });

    testWidgets('a tile its measure has nothing for is inert beside one that '
        'opens', (tester) async {
      final handle = tester.ensureSemantics();
      final tapped = <ReportTile>[];
      await pumpAt(
        tester,
        onTileTap: tapped.add,
        opensTile: (tile) => tile != ReportTile.hours,
      );
      final hours = tileOf(ReportTile.hours);
      expect(
        tester.getSemantics(hours),
        isSemantics(isButton: false, hasTapAction: false),
      );
      expect(
        find.descendant(of: hours, matching: find.byType(InkWell)),
        findsNothing,
      );
      expect(
        find.descendant(of: hours, matching: find.byType(FormChevron)),
        findsNothing,
      );
      expect(
        tester.getSemantics(tileOf(ReportTile.events)),
        isSemantics(isButton: true, hasTapAction: true),
      );
      await tester.tap(hours, warnIfMissed: false);
      await tester.tap(tileOf(ReportTile.events));
      expect(tapped, [ReportTile.events]);
      expect(inCard(FormChevron), findsNWidgets(allTiles.length - 1));
      handle.dispose();
    });

    for (final locale in ['en', 'de']) {
      for (final scale in [1.0, 1.3, 2.0]) {
        testWidgets('a mix of wired and inert tiles keeps the columns and '
            'the size, $locale $scale', (tester) async {
          List<(double, double)> columns() => [
            for (final value in allTiles)
              (
                tester.getRect(tileOf(value.tile)).left,
                tester.getRect(tileOf(value.tile)).width,
              ),
          ];
          await pumpAt(tester, locale: locale, scale: scale, onTileTap: (_) {});
          final wired = (
            columns(),
            tester.getSize(find.byType(ReportTotalsCard)),
          );
          await pumpAt(
            tester,
            locale: locale,
            scale: scale,
            onTileTap: (_) {},
            opensTile: (tile) =>
                tile != ReportTile.hours && tile != ReportTile.tasks,
          );
          // A list compares by identity inside a record: apart.
          expect(columns(), wired.$1);
          expect(tester.getSize(find.byType(ReportTotalsCard)), wired.$2);
          expect(tester.takeException(), isNull);
        });
      }
    }

    testWidgets('unwired: no ink, no chevron, no button', (tester) async {
      final handle = tester.ensureSemantics();
      await pumpAt(tester);
      expect(inCard(InkWell), findsNothing);
      expect(inCard(FormChevron), findsNothing);
      for (final value in allTiles) {
        expect(
          tester.getSemantics(tileOf(value.tile)),
          isSemantics(isButton: false, hasTapAction: false),
        );
      }
      handle.dispose();
    });

    // Real fonts: the chevron's box once measured a fraction of a dp over
    // Roboto's laid-out label line at 1.3, once per tile row.
    for (final scale in [1.0, 1.3, 2.0]) {
      testWidgets('wired, the card keeps the unwired size at $scale', (
        tester,
      ) async {
        for (final locale in ['en', 'de', 'ro']) {
          await pumpAt(tester, locale: locale, scale: scale);
          final unwired = tester.getSize(find.byType(ReportTotalsCard));
          await pumpAt(tester, locale: locale, scale: scale, onTileTap: (_) {});
          // A label the 22 dp narrower line wraps costs its line (the
          // details spec §12, risk 2); every other must cost nothing.
          final line = TextScaler.linear(
            scale,
          ).scale(FormMetrics.captionLineHeight);
          final wraps = [
            for (final value in allTiles)
              for (final paragraph in tester.renderObjectList<RenderParagraph>(
                find.descendant(
                  of: tileOf(value.tile),
                  matching: find.byType(RichText),
                ),
              ))
                if (paragraph.text.toPlainText() ==
                        ReportLabels(
                          lookupAppLocalizations(Locale(locale)),
                        ).tileLabel(value.tile) &&
                    paragraph.size.height > line + 1)
                  value.tile,
          ];
          if (wraps.isNotEmpty) continue;
          expect(
            tester.getSize(find.byType(ReportTotalsCard)),
            unwired,
            reason: '$locale $scale',
          );
        }
      });
    }

    // The column rule reads the value line, which the cue never touches.
    for (final locale in ['en', 'de']) {
      for (final scale in [1.0, 1.3, 2.0]) {
        testWidgets('the columns match the unwired card, $locale $scale', (
          tester,
        ) async {
          List<(double, double)> columns() => [
            for (final value in allTiles)
              (
                tester.getRect(tileOf(value.tile)).left,
                tester.getRect(tileOf(value.tile)).width,
              ),
          ];
          await pumpAt(tester, locale: locale, scale: scale);
          final unwired = columns();
          final dividers = tester.widgetList(inCard(VerticalDivider)).length;
          await pumpAt(tester, locale: locale, scale: scale, onTileTap: (_) {});
          expect(columns(), unwired);
          expect(tester.widgetList(inCard(VerticalDivider)).length, dividers);
          expect(tester.takeException(), isNull);
        });
      }
    }
  });
}
