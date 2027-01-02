@Timeout(Duration(seconds: 250))
library;

import 'dart:async';

import 'package:anta/constants/guide_metrics.dart';
import 'package:anta/constants/semantics_ids.dart';
import 'package:anta/constants/shell_metrics.dart';
import 'package:anta/l10n/app_localizations.dart';
import 'package:anta/models/calendar_guide_content.dart';
import 'package:anta/models/guide_book.dart';
import 'package:anta/models/notes_guide_content.dart';
import 'package:anta/models/sync_guide_content.dart';
import 'package:anta/pages/calendar_guide_topic_page.dart';
import 'package:anta/pages/guide_topic_page.dart';
import 'package:anta/widgets/calendar_guide_try_card.dart';
import 'package:anta/widgets/guide_panel.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:material_ui/material_ui.dart';

import '../goldens/support/golden_fonts.dart';
import 'support/guide_try_card_robot.dart';
import 'support/settings_panes_harness.dart';

/// Every "Try it" card in the pane of the Mac's guides, walked to its closing
/// line: as wide as a large phone gives it, and as high at the last step as at
/// the first. Each prints one `MAC-GUIDE-HEIGHT` line, its height being the
/// language's and the text size's, never pinned.
void main() {
  final app = SettingsPanesHarness()..register();

  setUpAll(() async {
    for (final locale in AppLocalizations.supportedLocales) {
      await initializeDateFormatting(locale.languageCode);
    }
    // Real glyphs: the slots measure text.
    await loadGoldenFonts();
  });
  setUp(GuidePanelRoute.forgetLastLeft);

  /// The day each page's demo opens on, the fasting card's in a fast.
  DateTime dayOf(CalendarGuideTopic topic) =>
      topic == CalendarGuideTopic.fasting
      ? DateTime(2027, 3, 17, 10)
      : DateTime(2026, 10, 14, 10);

  final cards =
      <
        ({
          String name,
          Widget page,
          GuideTryCardRobot Function(WidgetTester) robot,
        })
      >[
        for (final topic in CalendarGuideTopic.values)
          for (final card in topic.cards)
            (
              name: card.slug,
              page: CalendarGuideTopicPage(
                topic: topic,
                now: () => dayOf(topic),
              ),
              robot: (tester) => GuideTryCardRobot(tester, card.slug),
            ),
        for (final topic in NotesGuideTopic.values)
          for (final card in topic.editorCards)
            (
              name: 'notes ${card.spec.slug}',
              page: GuideTopicPage(book: GuideBook.notes, topic: topic),
              robot: (tester) =>
                  GuideTryCardRobot.book(tester, 'notes', card.spec.slug),
            ),
        for (final topic in SyncGuideTopic.values)
          for (final card in topic.demoCards)
            (
              name: 'sync ${card.slug}',
              page: GuideTopicPage(book: GuideBook.sync, topic: topic),
              robot: (tester) =>
                  GuideTryCardRobot.book(tester, 'sync', card.slug),
            ),
      ];

  const cells = [
    (locale: Locale('en'), textScale: 1.0, surface: Size(1280, 800)),
    (locale: Locale('de'), textScale: 1.0, surface: Size(1280, 800)),
    (locale: Locale('ro'), textScale: 1.0, surface: Size(1280, 800)),
    (
      locale: Locale('de'),
      textScale: 2.0,
      surface: Size(ShellMetrics.windowMinWidth, ShellMetrics.windowMinHeight),
    ),
  ];

  for (final card in cards) {
    for (final (:locale, :textScale, :surface) in cells) {
      final cell =
          '${locale.languageCode} $textScale, '
          '${surface.width.toInt()} × ${surface.height.toInt()}';
      testWidgets('${card.name} keeps its 380 and its height over every step, '
          '$cell', (tester) async {
        await app.shell.pump(
          tester,
          surface: surface,
          locale: locale,
          builder: app.builder(textScale: textScale),
        );
        unawaited(
          GuidePanelRoute.at(card.page, null).open(app.shell.navigator),
        );
        await app.settle(tester);
        final robot = card.robot(tester);
        await robot.reveal();

        final box = find.ancestor(
          of: find.bySemanticsIdentifier(
            SemanticsIds.calendarGuideTrySkip(robot.slug),
          ),
          matching: find.byType(CalendarGuideTryCard),
        );
        // The card and its stage, as they lie in the pane's list.
        (Size, Rect) measured() => (
          tester.getSize(box),
          robot.stageRect.shift(-tester.getTopLeft(box)),
        );
        final first = measured();
        final pane = tester.getRect(box);
        final drawn = tester.getRect(
          find.descendant(of: box, matching: find.byType(Column)).first,
        );
        expect(drawn.width, GuideMetrics.stageMaxWidth);
        expect(drawn.center.dx, pane.center.dx);
        expect(drawn.top - pane.top, 12);
        expect(robot.stageRect.center.dx, drawn.center.dx);
        expect(
          robot.stageRect.width,
          anyOf(drawn.width, drawn.width - 2 * GuideMetrics.cardInset),
        );
        expect(drawn.expandToInclude(robot.slotRect), drawn);

        var steps = 0;
        while (robot.canSkip) {
          await robot.skip();
          steps++;
          expect(measured(), first, reason: 'step $steps: ${robot.line}');
        }
        expect(steps, greaterThan(0));
        expect(tester.takeException(), isNull);
        debugPrint(
          'MAC-GUIDE-HEIGHT ${card.name} $cell: '
          'card ${first.$1.height.round()}, stage ${first.$2.height.round()}',
        );
        await tester.pumpWidget(const SizedBox.shrink());
      });
    }
  }
}
