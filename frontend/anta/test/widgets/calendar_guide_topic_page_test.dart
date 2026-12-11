import 'package:material_ui/material_ui.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:anta/constants/app_theme.dart';
import 'package:anta/constants/calendar_check_metrics.dart';
import 'package:anta/constants/form_metrics.dart';
import 'package:anta/constants/semantics_ids.dart';
import 'package:anta/database/database.dart';
import 'package:anta/l10n/app_localizations.dart';
import 'package:anta/l10n/app_localizations_de.dart';
import 'package:anta/l10n/app_localizations_en.dart';
import 'package:anta/l10n/app_localizations_ro.dart';
import 'package:anta/models/calendar_guide_content.dart';
import 'package:anta/pages/calendar_guide_topic_page.dart';
import 'package:anta/services/settings_service.dart';
import 'package:anta/widgets/settings_section_list.dart';

import '../database/support/db_test_support.dart';
import '../goldens/support/golden_fonts.dart';
import 'support/guide_try_card_robot.dart';

Widget _host(
  CalendarGuideTopic topic, {
  Locale locale = const Locale('en'),
  Brightness brightness = Brightness.light,
  TextScaler textScaler = TextScaler.noScaling,
}) {
  return MaterialApp(
    theme: brightness == Brightness.light ? AppTheme.light() : AppTheme.dark(),
    locale: locale,
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    builder: (context, child) => MediaQuery(
      data: MediaQuery.of(context).copyWith(textScaler: textScaler),
      child: child!,
    ),
    home: CalendarGuideTopicPage(topic: topic),
  );
}

Finder _list() => find
    .descendant(
      of: find.byType(SettingsSectionList),
      matching: find.byType(Scrollable),
    )
    .first;

Finder _row(String slug) =>
    find.bySemanticsIdentifier(SemanticsIds.calendarGuideRow(slug));

/// Moves the page's own list rather than dragging it: a drag in the middle
/// of the screen page lands on a stage's slot, which scrolls on its own.
Future<void> _scrollTo(WidgetTester tester, Finder finder) async {
  final position = tester.state<ScrollableState>(_list()).position;
  // German at text scale 2.0 on a 360-wide phone runs to many screens.
  for (var i = 0; i < 200 && finder.evaluate().isEmpty; i++) {
    position.jumpTo(
      (position.pixels + 300).clamp(0.0, position.maxScrollExtent),
    );
    await tester.pump();
  }
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
}

/// Every string drawn under [row], highlighted or not.
Iterable<String> _textsUnder(WidgetTester tester, Finder row) => tester
    .widgetList<Text>(find.descendant(of: row, matching: find.byType(Text)))
    .map((text) => text.data ?? text.textSpan!.toPlainText());

/// No laid-out text on the page is cut: every paragraph is as tall as its
/// lines need and none ran out of lines. The bar's title is the kit's bar's.
/// The unseen copies that size a slot are not drawn: a stand-in cut at its
/// row's limit is not a clipped label.
void _expectNoClippedText(WidgetTester tester) {
  final paragraphs = tester.renderObjectList<RenderParagraph>(
    find.descendant(
      of: find.byType(SettingsSectionList),
      matching: find.byType(RichText),
    ),
  );
  bool unseen(RenderObject paragraph) {
    for (RenderObject? o = paragraph; o != null; o = o.parent) {
      if (o is RenderOpacity && o.opacity == 0) return true;
    }
    return false;
  }

  for (final paragraph in paragraphs) {
    if (unseen(paragraph)) continue;
    final reason = paragraph.text.toPlainText();
    expect(paragraph.didExceedMaxLines, isFalse, reason: reason);
    expect(
      paragraph.size.height,
      moreOrLessEquals(
        paragraph.getMaxIntrinsicHeight(paragraph.size.width),
        epsilon: 0.01,
      ),
      reason: reason,
    );
  }
}

/// §7.5's keep list of docs/calendar-guide-page.md (D41): the frozen row ids
/// that survive the coach rework, page by page, in page order.
const Map<CalendarGuideTopic, List<String>> _slugs = {
  CalendarGuideTopic.screen: ['marks', 'views'],
  CalendarGuideTopic.events: [
    'description',
    'priority',
    'unsaved',
    'templates',
  ],
  CalendarGuideTopic.kinds: [
    'kinds-one-change',
    'kinds-tricky',
    'kinds-birthday',
    'kinds-only-repeat',
  ],
  CalendarGuideTopic.alerts: [
    'alert-kinds',
    'permissions',
    'ring',
    'open-often',
  ],
  CalendarGuideTopic.attendance: ['assume', 'rail', 'per-day'],
  CalendarGuideTopic.report: [
    'report-open',
    'report-categories',
    'report-missed',
    'report-digest',
  ],
  // The record's AO: opening, the rules, a period of one's own (§11), the
  // number, the history, the notices and how a check differs from a goal.
  CalendarGuideTopic.checks: [
    'checks-open',
    'checks-rules',
    'checks-timeframe',
    'checks-number',
    'checks-history',
    'checks-notices',
    'checks-goals',
  ],
  CalendarGuideTopic.categories: [
    'categories-where',
    'category',
    'cat-change',
    'cat-alerts',
  ],
  CalendarGuideTopic.finding: ['filters', 'overview'],
  CalendarGuideTopic.setup: [
    'settings',
    'setup-fasting',
    'setup-alerts',
    'language',
  ],
  // D64, the second review's: where, what the row says, her practice, hiding.
  CalendarGuideTopic.fasting: [
    'fasting-where',
    'fasting-rules',
    'fasting-practice',
    'fasting-hide',
  ],
  CalendarGuideTopic.good: ['opening', 'back', 'notes'],
};

void main() {
  final en = AppLocalizationsEn();
  late AppDatabase db;

  // Real glyphs: the test font draws every glyph a full em wide, and the
  // "Try it" stages hold real rows whose values clamp at two lines — the
  // clipping checks below would be measuring the font.
  setUpAll(loadGoldenFonts);

  // The events and kinds cards read the calendar's look once; an unbound
  // service would leave a half-built singleton behind for the next case.
  setUp(() async {
    db = await openTestDatabase();
    SettingsService.reset();
    SettingsService.forTesting(db);
  });

  tearDown(() async {
    SettingsService.reset();
    await db.close();
  });

  test('the catalogue holds the keep list, in order, each slug once', () {
    for (final topic in CalendarGuideTopic.values) {
      expect(
        topic.rows(en).map((row) => row.slug).toList(),
        _slugs[topic],
        reason: topic.slug,
      );
    }
    final all = [
      for (final topic in CalendarGuideTopic.values)
        ...topic.rows(en).map((row) => row.slug),
    ];
    expect(all.toSet(), hasLength(all.length));
  });

  test("checks: a period of one's own follows the rules, which name the "
      "editor's Repeats row (§11)", () {
    final rows = {
      for (final row in CalendarGuideTopic.checks.rows(en)) row.slug: row,
    };
    final timeframe = rows['checks-timeframe']!;
    expect(timeframe.icon, Icons.date_range_rounded);
    expect(timeframe.title, 'A period of your own');
    expect(
      timeframe.body,
      'In the form, “Repeats” sets how long a period is: “Custom…” makes it '
      'every 2 weeks, every 10 days or any length of your own. “Until” gives '
      'a check a last day; after it the check has ended and keeps its '
      "history. “Doesn't repeat” judges one timeframe as a whole — at least "
      '60 times in the next 3 months.',
    );
    expect(rows['checks-rules']!.body, contains('“Repeats”'));
    expect(rows['checks-rules']!.body, isNot(contains('“Every”')));
  });

  for (final topic in CalendarGuideTopic.values) {
    testWidgets('${topic.slug}: the heading, the lead and every row', (
      tester,
    ) async {
      await tester.pumpWidget(_host(topic));
      await tester.pumpAndSettle();

      expect(
        find.bySemanticsIdentifier(SemanticsIds.calendarGuideTopic(topic.slug)),
        findsOneWidget,
      );
      // The bar names the guide; the page's own name is the list's heading.
      expect(find.text(en.calendarGuideTitle), findsOneWidget);
      // No search field of the page's own; the finding card's is its stage's.
      expect(
        find.byType(TextField),
        topic == CalendarGuideTopic.finding ? findsOneWidget : findsNothing,
      );
      expect(
        find.descendant(
          of: find.bySemanticsIdentifier(
            SemanticsIds.calendarGuideTry(topic.slug),
          ),
          matching: find.byType(TextField),
        ),
        topic == CalendarGuideTopic.finding ? findsOneWidget : findsNothing,
      );
      final heading = tester
          .getSemantics(find.text(topic.title(en)))
          .getSemanticsData();
      expect(heading.flagsCollection.isHeader, isTrue);
      // The bar's title is the route's one level-1 heading; the page's own
      // name sits under it.
      expect(heading.headingLevel, 2);
      final levelOne = find.semantics.byPredicate(
        (node) => node.getSemanticsData().headingLevel == 1,
      );
      expect(levelOne, findsOne);
      expect(levelOne.evaluate().single.label, en.calendarGuideTitle);
      final lead = topic.lead(en);
      if (lead != null) expect(find.text(lead), findsOneWidget);
      // A page with something to try opens on its "Try it" card; "How it
      // works" follows it, under the kit's uppercase section header.
      final howItWorks = find.text(en.calendarGuideHowItWorks.toUpperCase());
      await _scrollTo(tester, howItWorks);
      expect(howItWorks, findsOneWidget);

      for (final row in topic.rows(en)) {
        await _scrollTo(tester, _row(row.slug));
        expect(_row(row.slug), findsOneWidget, reason: row.slug);
        expect(
          find.descendant(of: _row(row.slug), matching: find.text(row.title)),
          findsOneWidget,
          reason: row.slug,
        );
      }
    });
  }

  testWidgets('a row is read, never pressed, and TalkBack reads it as one '
      'node', (tester) async {
    await tester.pumpWidget(_host(CalendarGuideTopic.events));
    await tester.pumpAndSettle();

    final body = en.calendarGuideTemplatesBody(en.saveAsTemplate);
    await _scrollTo(tester, find.text(body));
    final row = _row('templates');
    expect(row, findsOneWidget);
    expect(
      find.descendant(of: row, matching: find.byType(ListTile)),
      findsNothing,
    );
    expect(
      find.descendant(of: row, matching: find.byType(InkWell)),
      findsNothing,
    );

    final titleNode = tester.getSemantics(
      find.text(en.calendarGuideTemplatesTitle),
    );
    final bodyNode = tester.getSemantics(find.text(body));
    expect(identical(titleNode, bodyNode), isTrue);
    final data = titleNode.getSemanticsData();
    expect(data.label, contains(en.calendarGuideTemplatesTitle));
    expect(data.label, contains(body));
    expect(data.hasAction(SemanticsAction.tap), isFalse);
    expect(data.flagsCollection.isButton, isFalse);
  });

  group('the guide quotes the live labels', () {
    for (final (locale, l10n, open, close) in [
      (const Locale('en'), en as AppLocalizations, '“', '”'),
      (const Locale('de'), AppLocalizationsDe() as AppLocalizations, '„', '“'),
    ]) {
      testWidgets('${locale.languageCode}: events', (tester) async {
        await tester.pumpWidget(
          _host(CalendarGuideTopic.events, locale: locale),
        );
        await tester.pumpAndSettle();

        await _scrollTo(tester, _row('unsaved'));
        expect(
          _textsUnder(tester, _row('unsaved')),
          contains(contains('$open${l10n.save}$close')),
        );
      });

      testWidgets('${locale.languageCode}: alerts', (tester) async {
        await tester.pumpWidget(
          _host(CalendarGuideTopic.alerts, locale: locale),
        );
        await tester.pumpAndSettle();

        await _scrollTo(tester, _row('alert-kinds'));
        expect(
          _textsUnder(tester, _row('alert-kinds')),
          contains(contains('$open${l10n.eventAlertModeRing}$close')),
        );
      });

      testWidgets('${locale.languageCode}: attendance', (tester) async {
        await tester.pumpWidget(
          _host(CalendarGuideTopic.attendance, locale: locale),
        );
        await tester.pumpAndSettle();

        await _scrollTo(tester, _row('rail'));
        expect(
          _textsUnder(tester, _row('rail')),
          contains(contains('$open${l10n.eventShowInDayRailAuto}$close')),
        );
      });

      testWidgets('${locale.languageCode}: fasting', (tester) async {
        await tester.pumpWidget(
          _host(CalendarGuideTopic.fasting, locale: locale),
        );
        await tester.pumpAndSettle();

        // The page the rows moved to and the row that opens the practice,
        // by the names they carry there.
        await _scrollTo(tester, _row('fasting-where'));
        expect(
          _textsUnder(tester, _row('fasting-where')),
          contains(contains('$open${l10n.fastingSettingsTitle}$close')),
        );
        await _scrollTo(tester, _row('fasting-practice'));
        expect(
          _textsUnder(tester, _row('fasting-practice')),
          contains(contains('$open${l10n.fastingPracticeRow}$close')),
        );
        await _scrollTo(tester, _row('fasting-hide'));
        expect(
          _textsUnder(tester, _row('fasting-hide')),
          contains(contains('$open${l10n.upcomingShowFasting}$close')),
        );
      });

      testWidgets('${locale.languageCode}: report', (tester) async {
        await tester.pumpWidget(
          _host(CalendarGuideTopic.report, locale: locale),
        );
        await tester.pumpAndSettle();

        await _scrollTo(tester, _row('report-digest'));
        expect(
          _textsUnder(tester, _row('report-digest')),
          contains(contains('$open${l10n.reportSendWeekly}$close')),
        );
      });

      // The record's AO: every control the page names, by its own label.
      testWidgets('${locale.languageCode}: checks', (tester) async {
        await tester.pumpWidget(
          _host(CalendarGuideTopic.checks, locale: locale),
        );
        await tester.pumpAndSettle();

        for (final (slug, labels) in [
          ('checks-open', [l10n.reportTitle, l10n.calendarChecks]),
          (
            'checks-rules',
            [
              l10n.calendarCheckAdd,
              l10n.categoryGoalTypeAtLeast,
              l10n.calendarCheckRepeats,
              l10n.calendarCheckKeptWhen,
            ],
          ),
          (
            'checks-timeframe',
            [
              l10n.calendarCheckRepeats,
              l10n.calendarCheckRepeatCustom,
              l10n.calendarCheckUntil,
              l10n.calendarCheckRepeatOnce,
            ],
          ),
          (
            'checks-number',
            [
              l10n.calendarCheckMeasureNumberItem,
              l10n.calendarCheckCustomPattern,
            ],
          ),
          ('checks-history', [l10n.calendarCheckLeaveOut('week')]),
          (
            'checks-notices',
            [l10n.calendarCheckResult, l10n.calendarCheckReminder],
          ),
          ('checks-goals', [l10n.categoryGoalLabel, l10n.reportTitle]),
        ]) {
          await _scrollTo(tester, _row(slug));
          for (final label in labels) {
            expect(
              _textsUnder(tester, _row(slug)),
              contains(contains('$open$label$close')),
              reason: '$slug $label',
            );
          }
        }
        // The rules' cap is the editor's, never a number typed in.
        expect(
          _textsUnder(tester, _row('checks-rules')),
          contains(contains(' ${CheckMetrics.maxRules} ')),
        );
      });

      // A1: the Categories page's own row, in the drawer and the ⋮.
      testWidgets('${locale.languageCode}: categories', (tester) async {
        await tester.pumpWidget(
          _host(CalendarGuideTopic.categories, locale: locale),
        );
        await tester.pumpAndSettle();

        await _scrollTo(tester, _row('categories-where'));
        final texts = _textsUnder(tester, _row('categories-where'));
        expect(texts, contains(l10n.calendarGuideCategoriesWhereTitle));
        expect(
          texts,
          contains(
            l10n.calendarGuideCategoriesWhereBody(l10n.calendarCategories),
          ),
        );
        expect(
          texts,
          contains(contains('$open${l10n.calendarCategories}$close')),
        );
      });

      // D12: the hub's path to Calendar settings, and the two pages that
      // left it, each by the name its hub row carries.
      testWidgets('${locale.languageCode}: setup', (tester) async {
        await tester.pumpWidget(
          _host(CalendarGuideTopic.setup, locale: locale),
        );
        await tester.pumpAndSettle();

        await _scrollTo(tester, _row('settings'));
        final settings = _textsUnder(tester, _row('settings'));
        expect(
          settings,
          contains(
            l10n.calendarGuideSettingsBody(
              l10n.settingsHubTitle,
              l10n.calendarSettings,
              l10n.save,
            ),
          ),
        );
        expect(
          settings,
          contains(contains('$open${l10n.settingsHubTitle}$close')),
        );
        await _scrollTo(tester, _row('setup-fasting'));
        final fasting = _textsUnder(tester, _row('setup-fasting'));
        expect(fasting, contains(l10n.fastingSettingsTitle));
        expect(
          fasting,
          contains(
            l10n.calendarGuideSetupFastingBody(
              l10n.settingsHubTitle,
              l10n.fastingSettingsTitle,
              l10n.calendarSettings,
            ),
          ),
        );
        await _scrollTo(tester, _row('setup-alerts'));
        final alerts = _textsUnder(tester, _row('setup-alerts'));
        expect(alerts, contains(l10n.alertSettingsTitle));
        expect(
          alerts,
          contains(
            l10n.calendarGuideSetupAlertsBody(
              l10n.settingsHubTitle,
              l10n.alertSettingsTitle,
              l10n.alertsTitle,
            ),
          ),
        );
      });
    }
  });

  // D51 and D52: in German at 2.0 on the small phone the stage the first
  // instruction points at starts on the first screen — the heading stops
  // growing at 1.5, and the events card's report no longer sizes its line.
  for (final topic in const [
    CalendarGuideTopic.events,
    CalendarGuideTopic.categories,
  ]) {
    testWidgets('${topic.slug}: de 2.0 on 360 × 780 opens with the stage on '
        'screen, under a heading clamped at 1.5', (tester) async {
      tester.view.physicalSize = const Size(360, 780);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(
        _host(
          topic,
          locale: const Locale('de'),
          textScaler: const TextScaler.linear(2.0),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);

      final stage = GuideTryCardRobot(tester, topic.slug).stageRect;
      expect(stage.top, lessThan(780));

      final heading = tester.renderObject<RenderParagraph>(
        find.descendant(
          of: find.text(topic.title(AppLocalizationsDe())),
          matching: find.byType(RichText),
        ),
      );
      expect(
        heading.textScaler.scale(FormMetrics.titleFontSize),
        lessThanOrEqualTo(1.5 * FormMetrics.titleFontSize),
      );
    });
  }

  group(
    'the kinds page: no overflow and no clipped label at text scale 2.0',
    () {
      for (final locale in const [Locale('de'), Locale('ro')]) {
        for (final size in const [Size(360, 780), Size(412, 915)]) {
          for (final brightness in Brightness.values) {
            testWidgets('${locale.languageCode} ${size.width.toInt()}×'
                '${size.height.toInt()} ${brightness.name}', (tester) async {
              tester.view.physicalSize = size;
              tester.view.devicePixelRatio = 1;
              addTearDown(tester.view.reset);

              await tester.pumpWidget(
                _host(
                  CalendarGuideTopic.kinds,
                  locale: locale,
                  brightness: brightness,
                  textScaler: const TextScaler.linear(2.0),
                ),
              );
              await tester.pumpAndSettle();
              expect(tester.takeException(), isNull);
              _expectNoClippedText(tester);

              for (final slug in _slugs[CalendarGuideTopic.kinds]!) {
                await _scrollTo(tester, _row(slug));
                await tester.pumpAndSettle();
                expect(tester.takeException(), isNull);
                _expectNoClippedText(tester);
              }
            });
          }
        }
      }
    },
  );

  // The report and checks pages have no card, so the stage groups never
  // reach them: their leads and their rows are checked here.
  for (final topic in const [
    CalendarGuideTopic.report,
    CalendarGuideTopic.checks,
  ]) {
    group(
      'the ${topic.slug} page: no overflow and no clipped label at text scale '
      '2.0',
      () {
        for (final locale in const [Locale('de'), Locale('ro')]) {
          for (final size in const [Size(360, 780), Size(412, 915)]) {
            for (final brightness in Brightness.values) {
              testWidgets('${locale.languageCode} ${size.width.toInt()}×'
                  '${size.height.toInt()} ${brightness.name}', (tester) async {
                tester.view.physicalSize = size;
                tester.view.devicePixelRatio = 1;
                addTearDown(tester.view.reset);

                await tester.pumpWidget(
                  _host(
                    topic,
                    locale: locale,
                    brightness: brightness,
                    textScaler: const TextScaler.linear(2.0),
                  ),
                );
                await tester.pumpAndSettle();
                expect(tester.takeException(), isNull);
                _expectNoClippedText(tester);

                for (final slug in _slugs[topic]!) {
                  await _scrollTo(tester, _row(slug));
                  await tester.pumpAndSettle();
                  expect(_row(slug), findsOneWidget, reason: slug);
                  expect(tester.takeException(), isNull);
                  _expectNoClippedText(tester);
                }
              });
            }
          }
        }
      },
    );
  }

  // The lead names the page through its placeholder: each language's own
  // word, in its own quotes.
  for (final (locale, l10n, open, close) in [
    (const Locale('de'), AppLocalizationsDe() as AppLocalizations, '„', '“'),
    (const Locale('ro'), AppLocalizationsRo() as AppLocalizations, '„', '”'),
  ]) {
    for (final (topic, name) in [
      (CalendarGuideTopic.report, l10n.reportTitle),
      (CalendarGuideTopic.checks, l10n.calendarChecks),
    ]) {
      testWidgets('${locale.languageCode}: the ${topic.slug} lead quotes the '
          'page\'s name', (tester) async {
        await tester.pumpWidget(_host(topic, locale: locale));
        await tester.pumpAndSettle();

        final lead = topic.lead(l10n)!;
        expect(lead, startsWith('$open$name$close'));
        expect(find.text(lead), findsOneWidget);
      });
    }
  }
}
