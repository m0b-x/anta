import 'dart:ui' show Tristate;

import 'package:material_ui/material_ui.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:anta/constants/app_colors.dart';
import 'package:anta/constants/app_theme.dart';
import 'package:anta/constants/calendar_categories.dart';
import 'package:anta/constants/calendar_icons.dart';
import 'package:anta/constants/category_kinds.dart';
import 'package:anta/constants/category_profiles.dart';
import 'package:anta/constants/event_presence.dart';
import 'package:anta/constants/report_metrics.dart';
import 'package:anta/constants/row_metrics.dart';
import 'package:anta/constants/semantics_ids.dart';
import 'package:anta/l10n/app_localizations.dart';
import 'package:anta/models/calendar_category.dart';
import 'package:anta/models/calendar_event.dart';
import 'package:anta/models/calendar_report.dart';
import 'package:anta/models/category_profile.dart';
import 'package:anta/models/recurrence_rule.dart';
import 'package:anta/utils/report_labels.dart';
import 'package:anta/widgets/event_avatar.dart';
import 'package:anta/widgets/form_rows.dart';
import 'package:anta/widgets/report_category_group.dart';
import 'package:anta/widgets/report_group_stack.dart';

import '../goldens/support/golden_fonts.dart';

/// What a group's callbacks were handed.
class _Log {
  int toggles = 0;
  int mores = 0;
  int showAsList = 0;
  int details = 0;
  final dated = <ReportDatedRow>[];
  final routines = <ReportRoutineRow>[];
  final presence = <(ReportDatedRow, bool)>[];
}

/// One group in a plain scroll view, holding its own open and expanded
/// state as the page will.
class _GroupHost extends StatefulWidget {
  const _GroupHost({
    super.key,
    required this.card,
    required this.group,
    required this.events,
    required this.log,
    required this.today,
    this.fraction = 0,
    this.open = true,
    this.spansMonths = false,
    this.listEnabled = true,
    this.measures,
    this.tag,
    this.detail = false,
  });

  final ReportCard card;
  final ReportCategoryGroup group;
  final Map<String, CalendarEvent> events;
  final _Log log;
  final DateTime today;
  final double fraction;
  final bool open;
  final bool spansMonths;

  /// Whether "Show as list" has a tap; without one it draws disabled.
  final bool listEnabled;

  /// A profiled category's measures, which its Categories header leads with.
  final ReportMeasures? measures;

  /// The tag a By tag group stands for.
  final ReportTag? tag;

  /// Whether "Over time" has a tap; without one the group draws no such row.
  final bool detail;

  @override
  State<_GroupHost> createState() => _GroupHostState();
}

class _GroupHostState extends State<_GroupHost> {
  late bool _open = widget.open;
  bool _expanded = false;

  @override
  Widget build(BuildContext context) {
    final log = widget.log;
    final rows = ReportGroupRows(
      card: widget.card,
      group: widget.group,
      events: widget.events,
      labels: ReportLabels(AppLocalizations.of(context)!),
      fraction: widget.fraction,
      open: _open,
      expanded: _expanded,
      onToggle: () {
        log.toggles++;
        setState(() => _open = !_open);
      },
      onMore: () {
        log.mores++;
        setState(() => _expanded = !_expanded);
      },
      onDatedTap: log.dated.add,
      onRoutineTap: log.routines.add,
      onPresence: (row, missed) => log.presence.add((row, missed)),
      onShowAsList: widget.listEnabled ? () => log.showAsList++ : null,
      onDetail: widget.detail ? () => log.details++ : null,
      today: widget.today,
      spansMonths: widget.spansMonths,
      use24Hour: MediaQuery.alwaysUse24HourFormatOf(context),
      measures: widget.measures,
      tag: widget.tag,
    );
    return CustomScrollView(
      slivers: [
        SliverPadding(
          padding: const EdgeInsets.symmetric(
            horizontal: RowMetrics.groupInset,
          ),
          sliver: SliverList(
            delegate: SliverChildBuilderDelegate(
              rows.build,
              childCount: rows.rowCount,
            ),
          ),
        ),
      ],
    );
  }
}

/// Several groups in one lazily built list, as the page lays a card's
/// groups into its one `SliverList`, each group's open state held here.
class _CardHost extends StatefulWidget {
  const _CardHost({
    required this.groups,
    required this.open,
    required this.events,
    required this.today,
  });

  final List<ReportCategoryGroup> groups;
  final List<bool> open;
  final Map<String, CalendarEvent> events;
  final DateTime today;

  @override
  State<_CardHost> createState() => _CardHostState();
}

class _CardHostState extends State<_CardHost> {
  late final List<bool> _open = [...widget.open];

  @override
  Widget build(BuildContext context) {
    final labels = ReportLabels(AppLocalizations.of(context)!);
    final builders = [
      for (final (i, group) in widget.groups.indexed)
        ReportGroupRows(
          card: ReportCard.categories,
          group: group,
          events: widget.events,
          labels: labels,
          open: _open[i],
          expanded: false,
          onToggle: () => setState(() => _open[i] = !_open[i]),
          onMore: () {},
          onDatedTap: (_) {},
          onRoutineTap: (_) {},
          today: widget.today,
          spansMonths: false,
          use24Hour: true,
        ),
    ];
    final slots = [
      for (final rows in builders)
        for (var i = 0; i < rows.rowCount; i++) (rows, i),
    ];
    final indexOf = {
      for (final (n, (rows, i)) in slots.indexed) rows.keyOf(i): n,
    };
    return ListView.builder(
      padding: const EdgeInsets.symmetric(horizontal: RowMetrics.groupInset),
      itemCount: slots.length,
      itemBuilder: (context, n) => slots[n].$1.build(context, slots[n].$2),
      findChildIndexCallback: (key) => indexOf[key],
    );
  }
}

/// The report's category groups (W, X) drawn alone: the header, the
/// preview of four and the disclosure rows, the three row kinds, the
/// Missed card's presence button, the 200-row cap, and §4.8's heights with
/// Roboto loaded.
void main() {
  setUpAll(loadGoldenFonts);

  final today = DateTime.utc(2026, 10, 30);

  /// A tracked, timed daily routine.
  final gym = CalendarEvent(
    id: 'e-gym',
    title: 'Gym',
    categoryId: 'gym',
    startDate: DateTime.utc(2026, 1, 1),
    rule: const DailyRecurrence(),
    time: const EventTime(startMinute: 18 * 60, durationMinutes: 60),
    tracksPresence: true,
  );

  /// A timed one-off.
  final pt = CalendarEvent(
    id: 'e-pt',
    title: 'PT session',
    categoryId: 'gym',
    startDate: DateTime.utc(2026, 10, 8),
    rule: const OneTimeRecurrence(),
    time: const EventTime(startMinute: 17 * 60, durationMinutes: 60),
  );

  /// A yearly birthday counting the years.
  final birthday = CalendarEvent(
    id: 'e-ana',
    title: "Ana's birthday",
    categoryId: 'birthday',
    startDate: DateTime.utc(1994, 10, 29),
    rule: const YearlyRecurrence(),
    countOccurrences: true,
    countStyle: OccurrenceCountStyle.elapsed,
  );

  /// An untimed to-do.
  final groceries = CalendarEvent(
    id: 'e-groceries',
    title: 'Groceries',
    categoryId: 'other',
    startDate: DateTime.utc(2026, 10, 30),
    rule: const OneTimeRecurrence(),
  );

  /// A timed weekly program numbering its weeks: Thursday 8 October is its
  /// third.
  final block = CalendarEvent(
    id: 'e-block',
    title: 'Strength block',
    categoryId: 'gym',
    startDate: DateTime.utc(2026, 9, 24),
    rule: const WeeklyRecurrence(weekdays: {DateTime.thursday}),
    time: const EventTime(startMinute: 18 * 60, durationMinutes: 60),
    countOccurrences: true,
  );

  final events = {
    for (final event in [gym, pt, birthday, groceries, block]) event.id: event,
  };

  /// Gym's aggregate row: 8 of 10 attended, 8 h.
  final routine = ReportRoutineRow(
    eventId: gym.id,
    attended: 8,
    total: 10,
    minutes: 480,
    latestDay: DateTime.utc(2026, 10, 29),
  );

  setUp(() {
    CalendarCategories.updateCache([
      for (final (index, seed) in CalendarCategories.builtInSeeds.indexed)
        CalendarCategory(
          id: seed.id,
          name: seed.kind.name,
          colorValue: seed.colorValue,
          iconKey: seed.iconKey,
          sortOrder: index,
          isBuiltIn: true,
        ),
    ]);
  });

  tearDown(() {
    EventPresence.resetCache();
    CalendarCategories.updateCache(const []);
  });

  /// [count] gym rows on consecutive days from 1 January.
  List<ReportRow> gymDays(int count) => [
    for (var i = 0; i < count; i++)
      ReportDatedRow(eventId: gym.id, day: DateTime.utc(2026, 1, 1 + i)),
  ];

  ReportCategoryGroup groupOf(
    List<ReportRow> rows, {
    String categoryId = 'gym',
    int? count,
    int minutes = 0,
    int missed = 0,
  }) => ReportCategoryGroup(
    categoryId: categoryId,
    count: count ?? rows.length,
    minutes: minutes,
    missed: missed,
    rows: rows,
  );

  Future<_Log> pump(
    WidgetTester tester,
    ReportCategoryGroup group, {
    ReportCard card = ReportCard.categories,
    double fraction = 0.5,
    bool open = true,
    bool spansMonths = false,
    Locale locale = const Locale('en'),
    double textScale = 1.0,
    Size surface = const Size(360, 780),
    Brightness brightness = Brightness.light,
    bool listEnabled = true,
    bool disableAnimations = false,
    ReportMeasures? measures,
    ReportTag? tag,
    bool boldText = false,
    bool detail = false,
  }) async {
    addTearDown(tester.view.reset);
    tester.view.devicePixelRatio = 1.0;
    tester.view.physicalSize = surface;
    final log = _Log();
    await tester.pumpWidget(
      MaterialApp(
        theme: brightness == Brightness.light
            ? AppTheme.light()
            : AppTheme.dark(),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        locale: locale,
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(
            textScaler: TextScaler.linear(textScale),
            alwaysUse24HourFormat: true,
            disableAnimations: disableAnimations,
            boldText: boldText,
          ),
          child: child!,
        ),
        home: Scaffold(
          // A fresh host per pump: a second pump in one test starts closed
          // to the first one's open and expanded state.
          body: _GroupHost(
            key: UniqueKey(),
            card: card,
            group: group,
            events: events,
            log: log,
            today: today,
            fraction: fraction,
            open: open,
            spansMonths: spansMonths,
            listEnabled: listEnabled,
            measures: measures,
            tag: tag,
            detail: detail,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    return log;
  }

  Finder byId(String id) => find.bySemanticsIdentifier(id);
  String rowId(String eventId, int month, int day) =>
      SemanticsIds.reportRow(eventId, DateTime.utc(2026, month, day));
  String header(ReportCard card, String categoryId) =>
      SemanticsIds.reportGroup(card.name, categoryId);
  String more(ReportCard card, String categoryId) =>
      SemanticsIds.reportGroupMore(card.name, categoryId);

  /// [parts] as the report joins them, the dot bound to the fact before it.
  String joined(List<String> parts) => parts.join(ReportLabels.separator);

  /// The picker row carrying [id] — `AutomationId` sits inside the row.
  Finder pickerOf(String id) => find.byWidgetPredicate(
    (widget) => widget is FormPickerRow && widget.identifier == id,
  );

  /// The subtitle a dated row draws: the caption under its title.
  String subtitleOf(WidgetTester tester, String id) {
    final caption = tester.widget<FormCaption>(
      find.descendant(of: byId(id), matching: find.byType(FormCaption)),
    );
    return caption.text;
  }

  group('folding', () {
    testWidgets('a twelve-row group opens on its header, four rows and '
        '"8 more"', (tester) async {
      await pump(tester, groupOf(gymDays(12)));
      expect(byId(header(ReportCard.categories, 'gym')), findsOneWidget);
      for (var day = 1; day <= 4; day++) {
        expect(byId(rowId(gym.id, 1, day)), findsOneWidget);
      }
      expect(byId(rowId(gym.id, 1, 5)), findsNothing);
      expect(find.text('8 more'), findsOneWidget);
      expect(find.text('Show less'), findsNothing);
    });

    testWidgets('"n more" shows every row in place and reads "Show less"; '
        'that folds back to four', (tester) async {
      final log = await pump(
        tester,
        groupOf(gymDays(12)),
        surface: const Size(360, 1600),
      );
      final aboveBefore = tester.getRect(byId(rowId(gym.id, 1, 4)));
      await tester.tap(byId(more(ReportCard.categories, 'gym')));
      await tester.pumpAndSettle();
      expect(log.mores, 1);
      for (var day = 1; day <= 12; day++) {
        expect(byId(rowId(gym.id, 1, day)), findsOneWidget);
      }
      expect(find.text('Show less'), findsOneWidget);
      expect(find.text('8 more'), findsNothing);
      expect(
        tester.getRect(byId(rowId(gym.id, 1, 4))),
        aboveBefore,
        reason: 'nothing above the tapped row moves',
      );

      await tester.tap(byId(more(ReportCard.categories, 'gym')));
      await tester.pumpAndSettle();
      expect(log.mores, 2);
      expect(byId(rowId(gym.id, 1, 5)), findsNothing);
      expect(find.text('8 more'), findsOneWidget);
    });

    testWidgets('a header tap calls onToggle; a closed group is its header '
        'alone', (tester) async {
      final log = await pump(tester, groupOf(gymDays(12)));
      await tester.tap(byId(header(ReportCard.categories, 'gym')));
      await tester.pumpAndSettle();
      expect(log.toggles, 1);
      expect(byId(rowId(gym.id, 1, 1)), findsNothing);
      expect(find.text('8 more'), findsNothing);
      expect(byId(header(ReportCard.categories, 'gym')), findsOneWidget);
      // The glyph turns half a turn while open, back when closed.
      expect(
        tester.widget<AnimatedRotation>(find.byType(AnimatedRotation)).turns,
        0,
      );
      // The named trailing part, as the disclosure row's (D46).
      final glyph = tester.widget<FormTrailingGlyph>(
        find.descendant(
          of: find.byType(AnimatedRotation),
          matching: find.byType(FormTrailingGlyph),
        ),
      );
      expect(glyph.icon, Icons.expand_more_rounded);
      expect(glyph.color, isNull);
    });

    testWidgets('a group of four or fewer has no disclosure row', (
      tester,
    ) async {
      await pump(tester, groupOf(gymDays(4)));
      expect(byId(more(ReportCard.categories, 'gym')), findsNothing);
      expect(byId(rowId(gym.id, 1, 4)), findsOneWidget);
    });

    ReportGroupRows expandedRows(int count) => ReportGroupRows(
      card: ReportCard.categories,
      group: groupOf(gymDays(count)),
      events: events,
      labels: ReportLabels(lookupAppLocalizations(const Locale('en'))),
      open: true,
      expanded: true,
      onToggle: () {},
      onMore: () {},
      onDatedTap: (_) {},
      onRoutineTap: (_) {},
      onShowAsList: () {},
      today: today,
      spansMonths: true,
      use24Hour: true,
    );

    test('200 rows end on "Show less" alone; 201 put "Show as list" before '
        'it', () {
      String slot(ReportGroupRows rows, int index) =>
          (rows.keyOf(index) as ValueKey<String>).value.split('/').last;

      final exact = expandedRows(ReportMetrics.maxListRows);
      // The header, 200 rows, Show less.
      expect(exact.rowCount, 1 + ReportMetrics.maxListRows + 1);
      expect(slot(exact, exact.rowCount - 1), 'more');
      expect(slot(exact, exact.rowCount - 2), isNot('list'));

      final over = expandedRows(ReportMetrics.maxListRows + 1);
      // The header, 200 rows, Show as list, Show less.
      expect(over.rowCount, 1 + ReportMetrics.maxListRows + 2);
      expect(slot(over, over.rowCount - 2), 'list');
      expect(slot(over, over.rowCount - 1), 'more');
    });

    testWidgets('past 200 rows the expansion stops at 200 and the row after '
        'reads "Show as list"', (tester) async {
      final group = groupOf(gymDays(250));
      expect(expandedRows(250).rowCount, 1 + ReportMetrics.maxListRows + 2);

      final log = await pump(tester, group, surface: const Size(360, 780));
      await tester.tap(byId(more(ReportCard.categories, 'gym')));
      await tester.pumpAndSettle();
      final list = find.byType(Scrollable);
      await tester.scrollUntilVisible(
        find.text('Show as list'),
        500,
        scrollable: list,
      );
      expect(find.text('Show as list'), findsOneWidget);
      expect(
        byId(SemanticsIds.reportRow(gym.id, DateTime.utc(2026, 7, 19))),
        findsOneWidget,
        reason: 'the 200th row',
      );
      expect(
        byId(SemanticsIds.reportRow(gym.id, DateTime.utc(2026, 7, 20))),
        findsNothing,
      );
      expect(
        byId(SemanticsIds.reportGroupList(ReportCard.categories.name, 'gym')),
        findsOneWidget,
      );
      await tester.tap(find.text('Show as list'));
      await tester.pumpAndSettle();
      expect(log.showAsList, 1);
      expect(find.text('Show less'), findsOneWidget);
    });

    testWidgets('"Show as list" with no tap is announced disabled and calls '
        'nothing; with one it says which group', (tester) async {
      final handle = tester.ensureSemantics();
      final listId = SemanticsIds.reportGroupList(
        ReportCard.categories.name,
        'gym',
      );
      Future<void> showList() async {
        await tester.tap(byId(more(ReportCard.categories, 'gym')));
        await tester.pumpAndSettle();
        await tester.scrollUntilVisible(
          byId(listId),
          500,
          scrollable: find.byType(Scrollable),
        );
      }

      await pump(tester, groupOf(gymDays(201)));
      await showList();
      var data = tester.getSemantics(byId(listId)).getSemanticsData();
      expect(data.label, 'Show Gym as a list');
      expect(data.flagsCollection.isEnabled, Tristate.isTrue);

      final log = await pump(tester, groupOf(gymDays(201)), listEnabled: false);
      await showList();
      data = tester.getSemantics(byId(listId)).getSemanticsData();
      expect(data.flagsCollection.isButton, isTrue);
      expect(data.flagsCollection.isEnabled, Tristate.isFalse);
      await tester.tap(find.text('Show as list'), warnIfMissed: false);
      await tester.pumpAndSettle();
      expect(log.showAsList, 0);
      handle.dispose();
    });

    testWidgets('a closed group\'s header alone draws as one card', (
      tester,
    ) async {
      await pump(tester, groupOf(gymDays(12)), open: false);
      final shell = tester.widget<FormRowShell>(find.byType(FormRowShell));
      expect(shell.first && shell.last, isTrue);
      final card = tester.widget<Material>(
        find
            .descendant(
              of: find.byType(FormRowShell),
              matching: find.byType(Material),
            )
            .first,
      );
      const round = Radius.circular(RowMetrics.groupRadius);
      expect(
        card.borderRadius,
        const BorderRadius.vertical(top: round, bottom: round),
      );
      expect(find.byType(Divider), findsNothing);
    });

    testWidgets('with animations off the glyph turns at once', (tester) async {
      await pump(tester, groupOf(gymDays(2)));
      expect(
        tester.widget<AnimatedRotation>(find.byType(AnimatedRotation)).duration,
        Durations.short4,
      );
      await pump(tester, groupOf(gymDays(2)), disableAnimations: true);
      expect(
        tester.widget<AnimatedRotation>(find.byType(AnimatedRotation)).duration,
        Duration.zero,
      );
    });

    testWidgets('opening a group keeps every later header\'s glyph where it '
        'was', (tester) async {
      addTearDown(tester.view.reset);
      tester.view.devicePixelRatio = 1.0;
      tester.view.physicalSize = const Size(360, 1600);
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light(),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          locale: const Locale('en'),
          home: Scaffold(
            body: _CardHost(
              // Opening Gym puts Cardio's header at the index Rest's
              // header held: unkeyed, Cardio would take over Rest's turned
              // glyph and rotate it back.
              groups: [
                groupOf(gymDays(1)),
                groupOf(gymDays(2), categoryId: 'cardio'),
                groupOf(gymDays(2), categoryId: 'rest'),
              ],
              open: const [false, false, true],
              events: events,
              today: today,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      double turnsOf(String categoryId) {
        final glyph = find.descendant(
          of: find.byWidgetPredicate(
            (widget) =>
                widget is FormMeterRow &&
                widget.identifier == header(ReportCard.categories, categoryId),
          ),
          matching: find.byType(RotationTransition),
        );
        return tester.widget<RotationTransition>(glyph).turns.value;
      }

      expect(turnsOf('cardio'), 0);
      expect(turnsOf('rest'), 0.5);
      await tester.tap(byId(header(ReportCard.categories, 'gym')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));
      expect(turnsOf('gym'), inExclusiveRange(0, 0.5));
      expect(turnsOf('cardio'), 0);
      expect(turnsOf('rest'), 0.5);
      await tester.pumpAndSettle();
      expect(turnsOf('gym'), 0.5);
      expect(turnsOf('cardio'), 0);
      expect(turnsOf('rest'), 0.5);
    });
  });

  group('disclosure rows', () {
    testWidgets('"8 more" and "Show less" announce their fold state and '
        'group; a semantics tap reaches onMore', (tester) async {
      final handle = tester.ensureSemantics();
      final log = await pump(
        tester,
        groupOf(gymDays(12)),
        surface: const Size(360, 1600),
      );
      final id = more(ReportCard.categories, 'gym');
      var data = tester.getSemantics(byId(id)).getSemanticsData();
      expect(data.label, '8 more in Gym');
      expect(data.flagsCollection.isButton, isTrue);
      expect(data.flagsCollection.isExpanded, Tristate.isFalse);

      tester.semantics.performAction(
        find.semantics.byLabel('8 more in Gym'),
        SemanticsAction.tap,
      );
      await tester.pumpAndSettle();
      expect(log.mores, 1);
      data = tester.getSemantics(byId(id)).getSemanticsData();
      expect(data.label, 'Show less of Gym');
      expect(data.flagsCollection.isExpanded, Tristate.isTrue);
      handle.dispose();
    });

    testWidgets('German at 2.0 reads "Weniger" on one line, and the '
        'disclosure is 52 in both fold states with no overflow', (
      tester,
    ) async {
      await pump(
        tester,
        groupOf(gymDays(6)),
        locale: const Locale('de'),
        textScale: 2.0,
        surface: const Size(360, 1600),
      );
      final id = more(ReportCard.categories, 'gym');
      double disclosure() => tester
          .getRect(
            find.ancestor(
              of: find.descendant(of: byId(id), matching: find.byType(Text)),
              matching: find.byType(FormActionRow),
            ),
          )
          .height;
      expect(disclosure(), closeTo(52, 0.5), reason: 'folded');
      await tester.tap(byId(id));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      final label = tester.renderObject<RenderParagraph>(find.text('Weniger'));
      final painter = TextPainter(
        text: label.text,
        textScaler: label.textScaler,
        textDirection: TextDirection.ltr,
      )..layout(maxWidth: label.size.width);
      addTearDown(painter.dispose);
      expect(painter.computeLineMetrics(), hasLength(1));
      expect(disclosure(), closeTo(52, 0.5), reason: 'expanded');
    });
  });

  group('header', () {
    testWidgets('one node: the spoken facts, expanded, the id, the tap', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      await pump(
        tester,
        groupOf(gymDays(12), count: 14, minutes: 792, missed: 2),
      );
      final node = tester.getSemantics(
        byId(header(ReportCard.categories, 'gym')),
      );
      final data = node.getSemanticsData();
      expect(node.childrenCount, 0);
      expect(data.label, 'Gym, 14 events, 13.2 hours, 2 missed');
      expect(data.flagsCollection.isButton, isTrue);
      expect(data.flagsCollection.isExpanded, Tristate.isTrue);
      expect(data.hasAction(SemanticsAction.tap), isTrue);
      expect(
        tester.widget<AnimatedRotation>(find.byType(AnimatedRotation)).turns,
        0.5,
      );
      handle.dispose();
    });

    testWidgets('the facts per card; the meter only on Categories', (
      tester,
    ) async {
      final rows = gymDays(2);
      await pump(
        tester,
        groupOf(rows, count: 14, minutes: 792, missed: 2),
        fraction: 1,
      );
      expect(find.text(joined(['14', '13.2 h', '2 missed'])), findsOneWidget);
      var meter = tester.widget<FormMeterRow>(find.byType(FormMeterRow));
      expect(meter.fraction, 1);
      expect(meter.label, 'Gym');

      await pump(
        tester,
        groupOf(rows, count: 2, missed: 2),
        card: ReportCard.missed,
      );
      expect(find.text('2 missed'), findsOneWidget);
      meter = tester.widget<FormMeterRow>(find.byType(FormMeterRow));
      expect(meter.fraction, isNull);
      expect(byId(header(ReportCard.missed, 'gym')), findsOneWidget);

      await pump(
        tester,
        groupOf(rows.sublist(0, 1), count: 1, minutes: 60),
        card: ReportCard.ahead,
      );
      expect(find.text(joined(['1', '1 h'])), findsOneWidget);
      expect(
        tester.widget<FormMeterRow>(find.byType(FormMeterRow)).fraction,
        isNull,
      );
      expect(byId(header(ReportCard.ahead, 'gym')), findsOneWidget);
    });

    testWidgets('the header avatar is the category\'s; child rows paint '
        'none', (tester) async {
      await pump(tester, groupOf(gymDays(3)));
      expect(find.byType(EventAvatar), findsOneWidget);
      expect(
        find.descendant(
          of: find.byType(FormMeterRow),
          matching: find.byType(EventAvatar),
        ),
        findsOneWidget,
      );
      // The rows' 40 dp slot stays, so their titles stand at x 70.
      final title = find.descendant(
        of: byId(rowId(gym.id, 1, 1)),
        matching: find.text('Gym'),
      );
      expect(
        tester.getTopLeft(title).dx,
        RowMetrics.groupInset + FormMetrics.dividerIndentTitle,
      );
    });

    testWidgets('the header\'s name, a routine\'s title and the disclosure '
        'label all start at x 70', (tester) async {
      await pump(tester, groupOf([routine, ...gymDays(6)]));
      const x = RowMetrics.groupInset + FormMetrics.dividerIndentTitle;
      final name = find.descendant(
        of: find.byType(FormMeterRow),
        matching: find.text('Gym'),
      );
      final title = find.descendant(
        of: pickerOf(SemanticsIds.reportRoutine(gym.id)),
        matching: find.text('Gym'),
      );
      expect(tester.getTopLeft(name).dx, x);
      expect(tester.getTopLeft(title).dx, x);
      expect(tester.getTopLeft(find.text('3 more')).dx, x);
    });
  });

  group('rows', () {
    testWidgets('a routine aggregate reads the attended count and "8 of 10 '
        'attended · 8 h"; a tap hands it back', (tester) async {
      final log = await pump(tester, groupOf([routine], count: 8));
      final row = byId(SemanticsIds.reportRoutine(gym.id));
      expect(row, findsOneWidget);
      final picker = tester.widget<FormPickerRow>(
        pickerOf(SemanticsIds.reportRoutine(gym.id)),
      );
      expect(picker.value, '8');
      expect(picker.caption, joined(['8 of 10 attended', '8 h']));
      await tester.tap(row);
      expect(log.routines, [routine]);
    });

    testWidgets('a timed one-off reads its day, its start and its duration', (
      tester,
    ) async {
      final row = ReportDatedRow(
        eventId: pt.id,
        day: DateTime.utc(2026, 10, 8),
      );
      final log = await pump(tester, groupOf([row]));
      final id = rowId(pt.id, 10, 8);
      expect(subtitleOf(tester, id), joined(['Thu 8', '17:00', '1 h']));
      await tester.tap(byId(id));
      expect(log.dated, [row]);
    });

    testWidgets('a counted timed repeat puts its count label after the '
        'duration', (tester) async {
      await pump(
        tester,
        groupOf([
          ReportDatedRow(eventId: block.id, day: DateTime.utc(2026, 10, 8)),
        ]),
      );
      expect(
        subtitleOf(tester, rowId(block.id, 10, 8)),
        joined(['Thu 8', '18:00', '1 h', 'Week 3']),
      );
    });

    testWidgets('a birthday reads its count label; a to-do its tasks; the '
        'month joins the day across months', (tester) async {
      final ana = ReportDatedRow(
        eventId: birthday.id,
        day: DateTime.utc(2026, 10, 29),
      );
      final todo = ReportDatedRow(
        eventId: groceries.id,
        day: DateTime.utc(2026, 10, 30),
        tasks: const ReportTaskCount(5, 8),
      );
      await pump(tester, groupOf([ana, todo], categoryId: 'other'));
      expect(
        subtitleOf(tester, rowId(birthday.id, 10, 29)),
        joined(['Thu 29', '32 years']),
      );
      expect(
        subtitleOf(tester, rowId(groceries.id, 10, 30)),
        joined(['Fri 30', '5 of 8 tasks']),
      );

      await pump(
        tester,
        groupOf([ana], categoryId: 'birthday'),
        spansMonths: true,
      );
      expect(
        subtitleOf(tester, rowId(birthday.id, 10, 29)),
        joined(['Thu 29 Oct', '32 years']),
      );
    });

    testWidgets('a Missed row is drawn whole with the presence button, which '
        'asks to mark the day present', (tester) async {
      final day = DateTime.utc(2026, 10, 27);
      final row = ReportDatedRow(eventId: gym.id, day: day, missed: true);
      final log = await pump(
        tester,
        groupOf([row], missed: 1),
        card: ReportCard.missed,
      );
      final id = SemanticsIds.reportRow(gym.id, day);
      expect(
        find.ancestor(of: byId(id), matching: find.byType(Opacity)),
        findsNothing,
      );
      expect(
        find.descendant(of: byId(id), matching: find.byType(Opacity)),
        findsNothing,
      );
      final button = byId(SemanticsIds.reportRowPresence(gym.id, day));
      expect(button, findsOneWidget);
      expect(find.byIcon(Icons.event_available_rounded), findsOneWidget);
      expect(
        tester
            .widget<FormTrailingButton>(find.byType(FormTrailingButton))
            .tooltip,
        'Mark as present',
      );
      await tester.tap(button);
      expect(log.presence, [(row, false)]);
      expect(log.dated, isEmpty);
    });

    testWidgets('a Missed row\'s button says its kind\'s verb', (tester) async {
      CategoryProfiles.updateCache({
        'gym': const CategoryProfile(
          id: 'p1',
          categoryId: 'gym',
          kind: CategoryKind.workout,
        ),
      });
      addTearDown(CategoryProfiles.resetCache);
      final day = DateTime.utc(2026, 10, 27);
      await pump(
        tester,
        groupOf([
          ReportDatedRow(eventId: gym.id, day: day, missed: true),
        ], missed: 1),
        card: ReportCard.missed,
      );
      expect(
        tester
            .widget<FormTrailingButton>(find.byType(FormTrailingButton))
            .tooltip,
        'Mark as attended',
      );
    });

    testWidgets('an Ahead row of a tracked event carries no button', (
      tester,
    ) async {
      final day = DateTime.utc(2026, 10, 31);
      await pump(
        tester,
        groupOf([ReportDatedRow(eventId: gym.id, day: day)]),
        card: ReportCard.ahead,
      );
      expect(byId(SemanticsIds.reportRow(gym.id, day)), findsOneWidget);
      expect(byId(SemanticsIds.reportRowPresence(gym.id, day)), findsNothing);
      expect(find.byType(FormTrailingButton), findsNothing);
    });
  });

  group('geometry', () {
    for (final (scale, headerHeight, rowHeight) in [
      (1.0, 66.0, 62.0),
      (1.3, 77.4, 67.0),
      (2.0, 104.0, 94.0),
    ]) {
      testWidgets('at $scale the header is $headerHeight, a row $rowHeight, '
          'a routine row too, the disclosure row at least 48', (tester) async {
        await pump(
          tester,
          groupOf([routine, ...gymDays(6)], count: 14, minutes: 792, missed: 2),
          textScale: scale,
          surface: const Size(360, 1600),
        );
        expect(
          tester.getSize(find.byType(FormMeterRow)).height,
          closeTo(headerHeight, 1),
        );
        final dated = tester.getSize(pickerOf(rowId(gym.id, 1, 1))).height;
        expect(dated, closeTo(rowHeight, 1));
        // Exactly, not within a pixel: "Show less" reads any built child
        // row's height for the rows above the viewport, whatever their kind.
        expect(
          tester.getSize(pickerOf(SemanticsIds.reportRoutine(gym.id))).height,
          dated,
        );
        expect(
          tester.getSize(find.byType(FormActionRow)).height,
          greaterThanOrEqualTo(FormMetrics.rowMinHeight),
        );
      });
    }

    for (final brightness in Brightness.values) {
      testWidgets('German at 2.0 on 360 lays out with no exception '
          '(${brightness.name})', (tester) async {
        await pump(
          tester,
          groupOf([routine, ...gymDays(6)], count: 14, minutes: 792, missed: 2),
          locale: const Locale('de'),
          textScale: 2.0,
          brightness: brightness,
        );
        expect(find.text('3 weitere'), findsOneWidget);
      });
    }

    group('a profiled header', () {
      const hoursPrimary = ReportMeasures(
        categoryId: 'gym',
        primary: ReportMeasure.hours,
        profiled: true,
        minutes: 31 * 60,
      );
      const attendancePrimary = ReportMeasures(
        categoryId: 'gym',
        primary: ReportMeasure.attendance,
        profiled: true,
        attended: 8,
        tracked: 10,
      );
      final profiled = groupOf(
        gymDays(6),
        count: 12,
        minutes: 31 * 60,
        missed: 2,
      );

      testWidgets('leads with its primary: "31 h · 12 · 2 missed", spoken '
          'primary first', (tester) async {
        final handle = tester.ensureSemantics();
        await pump(tester, profiled, measures: hoursPrimary);
        expect(
          tester.widget<FormMeterRow>(find.byType(FormMeterRow)).caption,
          joined(['31 h', '12', '2 missed']),
        );
        expect(
          tester.getSemantics(byId(header(ReportCard.categories, 'gym'))).label,
          'Gym, 31 hours, 12 events, 2 missed',
        );
        handle.dispose();
      });

      for (final locale in const ['de', 'ro']) {
        testWidgets('$locale at 2.0 keeps 104 and the labels\' facts inside '
            'one caption line, for an hours and an attendance primary', (
          tester,
        ) async {
          final labels = ReportLabels(lookupAppLocalizations(Locale(locale)));
          for (final measures in [hoursPrimary, attendancePrimary]) {
            final reason = '${measures.primary.name} in $locale';
            await pump(
              tester,
              profiled,
              measures: measures,
              locale: Locale(locale),
              textScale: 2.0,
            );
            final row = find.byType(FormMeterRow);
            final facts = labels.groupFacts(
              ReportCard.categories,
              profiled,
              measures: measures,
            );
            expect(
              tester.widget<FormMeterRow>(row).caption,
              facts,
              reason: reason,
            );
            expect(tester.getSize(row).height, closeTo(104, 1), reason: reason);
            // The one-line slot that shrinks: as tall as one caption line,
            // the text on one line inside it however long the facts run.
            final slot = find.ancestor(
              of: find.text(facts),
              matching: find.byType(FittedBox),
            );
            expect(
              tester.getSize(slot).height,
              closeTo(FormMetrics.captionLineHeight * 2.0, 0.5),
              reason: reason,
            );
            final paragraph = tester.renderObject<RenderParagraph>(
              find.descendant(
                of: find.text(facts),
                matching: find.byType(RichText),
              ),
            );
            expect(
              paragraph
                  .getBoxesForSelection(
                    TextSelection(baseOffset: 0, extentOffset: facts.length),
                  )
                  .map((box) => box.top)
                  .toSet(),
              hasLength(1),
              reason: reason,
            );
            expect(paragraph.didExceedMaxLines, isFalse, reason: reason);
          }
        });
      }
    });

    testWidgets('dark: the group wears the dark row surface at the light '
        'geometry', (tester) async {
      await pump(
        tester,
        groupOf([routine, ...gymDays(6)], count: 14, minutes: 792, missed: 2),
        brightness: Brightness.dark,
      );
      final header = tester.widget<Material>(
        find
            .descendant(
              of: find.byType(FormRowShell).first,
              matching: find.byType(Material),
            )
            .first,
      );
      expect(header.color, AppTheme.dark().colorScheme.rowGroup);
      expect(tester.getSize(find.byType(FormMeterRow)).height, closeTo(66, 1));
      expect(
        tester.getSize(pickerOf(rowId(gym.id, 1, 1))).height,
        closeTo(62, 1),
      );
      expect(find.text('3 more'), findsOneWidget);
    });
  });

  group('Over time', () {
    final detailId = SemanticsIds.reportDetailGroupOpen(
      ReportCard.categories.name,
      'gym',
    );

    /// The [FormActionRow] whose semantics carry [id].
    Finder actionRow(String id) => find.ancestor(
      of: find.descendant(of: byId(id), matching: find.byType(Text)),
      matching: find.byType(FormActionRow),
    );

    ReportGroupRows rowsOf(
      int count, {
      ReportCard card = ReportCard.categories,
      bool open = true,
      bool expanded = false,
      bool wired = true,
    }) => ReportGroupRows(
      card: card,
      group: groupOf(gymDays(count)),
      events: events,
      labels: ReportLabels(lookupAppLocalizations(const Locale('en'))),
      open: open,
      expanded: expanded,
      onToggle: () {},
      onMore: () {},
      onShowAsList: () {},
      onDetail: wired ? () {} : null,
      today: today,
      spansMonths: true,
      use24Hour: true,
    );

    String slot(ReportGroupRows rows, int index) =>
        (rows.keyOf(index) as ValueKey<String>).value.split('/').last;

    /// "Over time" starts right under [above], the shell's hairline between.
    void expectUnder(WidgetTester tester, Finder above, {String? reason}) {
      final top = tester.getRect(actionRow(detailId)).top;
      final bottom = tester.getRect(above).bottom;
      expect(top, greaterThanOrEqualTo(bottom), reason: reason);
      expect(top, lessThanOrEqualTo(bottom + 1), reason: reason);
    }

    test('wired and open, every combination gains one row, last, under its '
        'own stable key; the rows before it keep their keys', () {
      for (final count in [3, 4, 12, ReportMetrics.maxListRows + 1]) {
        for (final expanded in [false, true]) {
          for (final open in [false, true]) {
            final plain = rowsOf(
              count,
              open: open,
              expanded: expanded,
              wired: false,
            );
            final wired = rowsOf(count, open: open, expanded: expanded);
            final reason = '$count rows, open $open, expanded $expanded';
            expect(
              wired.rowCount,
              plain.rowCount + (open ? 1 : 0),
              reason: reason,
            );
            for (var i = 0; i < plain.rowCount; i++) {
              expect(wired.keyOf(i), plain.keyOf(i), reason: '$reason, $i');
            }
            final keys = {
              for (var i = 0; i < wired.rowCount; i++) wired.keyOf(i),
            };
            expect(keys, hasLength(wired.rowCount), reason: reason);
            if (open) {
              expect(
                wired.keyOf(wired.rowCount - 1),
                ValueKey<String>('categories/gym/detail'),
                reason: reason,
              );
            } else {
              expect(slot(wired, wired.rowCount - 1), 'h', reason: reason);
            }
          }
        }
      }
    });

    test('a capped expansion ends Show as list, Show less, Over time', () {
      final rows = rowsOf(ReportMetrics.maxListRows + 1, expanded: true);
      expect(rows.rowCount, 1 + ReportMetrics.maxListRows + 3);
      expect(slot(rows, rows.rowCount - 3), 'list');
      expect(slot(rows, rows.rowCount - 2), 'more');
      expect(slot(rows, rows.rowCount - 1), 'detail');
    });

    test('a Missed or an Ahead group never gains it, wired or not', () {
      for (final card in [ReportCard.missed, ReportCard.ahead]) {
        expect(
          rowsOf(12, card: card).rowCount,
          rowsOf(12, card: card, wired: false).rowCount,
          reason: card.name,
        );
      }
    });

    testWidgets('an open wired group ends in "Over time": after "n more", '
        'and after "Show less" once expanded', (tester) async {
      await pump(
        tester,
        groupOf(gymDays(12)),
        detail: true,
        surface: const Size(360, 1600),
      );
      final moreId = more(ReportCard.categories, 'gym');
      expect(byId(detailId), findsOneWidget);
      expectUnder(tester, actionRow(moreId), reason: 'under "8 more"');
      await tester.tap(byId(moreId));
      await tester.pumpAndSettle();
      expect(find.text('Show less'), findsOneWidget);
      expectUnder(tester, actionRow(moreId), reason: 'under "Show less"');
      expect(
        tester.getRect(actionRow(detailId)).top,
        greaterThan(tester.getRect(pickerOf(rowId(gym.id, 1, 12))).top),
        reason: 'under the last row',
      );
    });

    testWidgets('a short group with no disclosure ends in it under its last '
        'row', (tester) async {
      await pump(tester, groupOf(gymDays(3)), detail: true);
      expect(byId(more(ReportCard.categories, 'gym')), findsNothing);
      expectUnder(tester, pickerOf(rowId(gym.id, 1, 3)));
    });

    testWidgets('absent while closed, while unwired, and on a wired Missed '
        'or Ahead group', (tester) async {
      await pump(tester, groupOf(gymDays(12)), detail: true, open: false);
      expect(byId(detailId), findsNothing);
      await tester.tap(byId(header(ReportCard.categories, 'gym')));
      await tester.pumpAndSettle();
      expect(byId(detailId), findsOneWidget, reason: 'opened');

      await pump(tester, groupOf(gymDays(12)));
      expect(byId(detailId), findsNothing);
      expect(find.text('Over time'), findsNothing);

      for (final card in [ReportCard.missed, ReportCard.ahead]) {
        await pump(
          tester,
          groupOf(gymDays(12), missed: 12),
          card: card,
          detail: true,
        );
        expect(
          byId(SemanticsIds.reportDetailGroupOpen(card.name, 'gym')),
          findsNothing,
          reason: card.name,
        );
        expect(find.text('Over time'), findsNothing, reason: card.name);
      }
    });

    testWidgets('one button node: "Gym over time", its id, a tap that '
        'reaches onDetail', (tester) async {
      final handle = tester.ensureSemantics();
      final log = await pump(tester, groupOf(gymDays(12)), detail: true);
      final data = tester.getSemantics(byId(detailId)).getSemanticsData();
      expect(data.label, 'Gym over time');
      expect(data.flagsCollection.isButton, isTrue);
      expect(data.flagsCollection.isEnabled, Tristate.isTrue);
      expect(find.text('Over time'), findsOneWidget);
      await tester.tap(byId(detailId));
      await tester.pumpAndSettle();
      expect(log.details, 1);
      expect(log.toggles, 0);
      expect(log.mores, 0);
      expect(byId(detailId), findsOneWidget, reason: 'the group stays open');
      handle.dispose();
    });

    testWidgets('48 at 1.0; German at 2.0 on 360 reads "Im Zeitverlauf" '
        'with no overflow, 52 as the other disclosure rows', (tester) async {
      await pump(tester, groupOf(gymDays(12)), detail: true);
      expect(tester.getSize(actionRow(detailId)).height, closeTo(48, 0.5));

      await pump(
        tester,
        groupOf(gymDays(12)),
        detail: true,
        locale: const Locale('de'),
        textScale: 2.0,
        surface: const Size(360, 1600),
      );
      expect(find.text('Im Zeitverlauf'), findsOneWidget);
      expect(tester.getSize(actionRow(detailId)).height, closeTo(52, 0.5));
    });
  });

  group('By tag', () {
    DateTime gymDay(int day) => DateTime.utc(2026, 1, day);

    /// [count] tagged gym days from 1 January.
    List<ReportDatedRow> tagDays(int count) => [
      for (var i = 0; i < count; i++)
        ReportDatedRow(eventId: gym.id, day: DateTime.utc(2026, 1, 1 + i)),
    ];

    /// A tag first seen in [categoryId], last seen on Saturday 24 October,
    /// six days before today, unless [lastSeenDay] says otherwise.
    ReportTag tagOf({
      String label = 'ana',
      CategoryKind kind = CategoryKind.social,
      String categoryId = 'birthday',
      int events = 1,
      int? count,
      int spentCents = 0,
      List<ReportDatedRow>? rows,
      DateTime? lastSeenDay,
    }) {
      final days = rows ?? tagDays(6);
      return ReportTag(
        key: label.toLowerCase(),
        label: label,
        events: events,
        count: count ?? days.length,
        minutes: 0,
        spentCents: spentCents,
        lastSeenDay: lastSeenDay ?? DateTime.utc(2026, 10, 24),
        categoryIds: [categoryId, 'other'],
        kind: kind,
        rows: days,
      );
    }

    final ana = tagOf();
    final rome = tagOf(
      label: 'Rome',
      kind: CategoryKind.trip,
      categoryId: 'holiday',
      events: 2,
      count: 5,
    );
    final car = tagOf(
      label: 'car',
      kind: CategoryKind.maintenance,
      categoryId: 'other',
      count: 3,
      spentCents: 124000,
    );

    ReportCategoryGroup groupFor(ReportTag tag) =>
        ReportGroupStack.tagGroups([tag]).single;

    Future<_Log> pumpTag(
      WidgetTester tester,
      ReportTag tag, {
      bool open = false,
      double fraction = 0.5,
      bool spansMonths = false,
      Locale locale = const Locale('en'),
      double textScale = 1.0,
      Size surface = const Size(360, 780),
      Brightness brightness = Brightness.light,
      bool boldText = false,
      bool detail = false,
    }) => pump(
      tester,
      groupFor(tag),
      card: ReportCard.tags,
      tag: tag,
      detail: detail,
      open: open,
      fraction: fraction,
      spansMonths: spansMonths,
      locale: locale,
      textScale: textScale,
      surface: surface,
      brightness: brightness,
      boldText: boldText,
    );

    final noBreak = String.fromCharCode(0x00A0);
    Finder headerRow() => find.byType(FormMeterRow);
    String captionOf(WidgetTester tester) =>
        tester.widget<FormMeterRow>(headerRow()).caption!;

    testWidgets('the header: "#ana" in its noun\'s category\'s avatar and '
        'meter colour, two facts, spoken "tag ana", closed, report-tag-ana', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      final log = await pumpTag(tester, ana, fraction: 0.75);
      final category = CalendarCategories.resolve('birthday');
      final row = tester.widget<FormMeterRow>(headerRow());
      expect(row.label, '#ana');
      expect(row.fraction, 0.75);
      expect(row.meterColor, category.color);
      final avatar = tester.widget<EventAvatar>(find.byType(EventAvatar));
      expect(avatar.icon, CalendarIcons.forKey(category.iconKey));
      expect(avatar.color, category.color);
      expect(
        captionOf(tester).replaceAll(noBreak, ' '),
        '6 evenings · last Sat 24',
      );

      expect(SemanticsIds.reportTag('ana'), 'report-tag-ana');
      final node = tester.getSemantics(byId(SemanticsIds.reportTag('ana')));
      var data = node.getSemanticsData();
      expect(node.childrenCount, 0);
      expect(
        data.label.replaceAll(noBreak, ' '),
        'tag ana, 6 evenings, last Saturday 24 October',
      );
      expect(data.flagsCollection.isButton, isTrue);
      expect(data.flagsCollection.isExpanded, Tristate.isFalse);
      expect(
        byId(SemanticsIds.reportTagRow('ana', gym.id, gymDay(1))),
        findsNothing,
      );

      await tester.tap(byId(SemanticsIds.reportTag('ana')));
      await tester.pumpAndSettle();
      expect(log.toggles, 1);
      data = tester
          .getSemantics(byId(SemanticsIds.reportTag('ana')))
          .getSemanticsData();
      expect(data.flagsCollection.isExpanded, Tristate.isTrue);
      expect(
        byId(SemanticsIds.reportTagRow('ana', gym.id, gymDay(1))),
        findsOneWidget,
      );
      handle.dispose();
    });

    testWidgets('the facts per kind: a Trip\'s events and days, '
        'Maintenance\'s money, in every locale the labels\' words', (
      tester,
    ) async {
      await pumpTag(tester, rome);
      expect(captionOf(tester).replaceAll(noBreak, ' '), '2 trips · 5 days');
      expect(
        tester.widget<FormMeterRow>(headerRow()).meterColor,
        CalendarCategories.resolve('holiday').color,
      );
      for (final locale in const ['en', 'de', 'ro']) {
        final labels = ReportLabels(lookupAppLocalizations(Locale(locale)));
        for (final tag in [ana, rome, car]) {
          await pumpTag(tester, tag, locale: Locale(locale));
          final words = labels.tagWords(tag, spansMonths: false, today: today);
          expect(
            captionOf(tester),
            words.caption,
            reason: '${tag.key} $locale',
          );
          expect(
            tester.widget<FormMeterRow>(headerRow()).semanticsLabel,
            words.spoken,
            reason: '${tag.key} $locale',
          );
        }
      }
    });

    testWidgets('open, the dated rows carry report-tag-row ids and no '
        'presence button; "2 more" and "Show less" carry report-tag-more', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      final log = await pumpTag(
        tester,
        ana,
        open: true,
        surface: const Size(360, 1600),
      );
      expect(
        SemanticsIds.reportTagRow('ana', gym.id, gymDay(1)),
        'report-tag-row-ana-e-gym-2026-01-01',
      );
      for (var day = 1; day <= 4; day++) {
        expect(
          byId(SemanticsIds.reportTagRow('ana', gym.id, gymDay(day))),
          findsOneWidget,
        );
        expect(byId(rowId(gym.id, 1, day)), findsNothing);
      }
      expect(
        byId(SemanticsIds.reportTagRow('ana', gym.id, gymDay(5))),
        findsNothing,
      );
      expect(find.byType(FormTrailingButton), findsNothing);
      // The Categories rows' words, unchanged.
      expect(
        subtitleOf(tester, SemanticsIds.reportTagRow('ana', gym.id, gymDay(1))),
        joined(['Thu 1', '18:00', '1 h']),
      );

      final id = SemanticsIds.reportTagMore('ana');
      expect(id, 'report-tag-more-ana');
      var data = tester.getSemantics(byId(id)).getSemanticsData();
      expect(data.label, '2 more in tag ana');
      expect(data.flagsCollection.isExpanded, Tristate.isFalse);
      await tester.tap(byId(id));
      await tester.pumpAndSettle();
      expect(log.mores, 1);
      expect(
        byId(SemanticsIds.reportTagRow('ana', gym.id, gymDay(6))),
        findsOneWidget,
      );
      data = tester.getSemantics(byId(id)).getSemanticsData();
      expect(data.label, 'Show less of tag ana');
      expect(data.flagsCollection.isExpanded, Tristate.isTrue);
      await tester.tap(byId(id));
      await tester.pumpAndSettle();
      expect(log.mores, 2);
      expect(
        byId(SemanticsIds.reportTagRow('ana', gym.id, gymDay(5))),
        findsNothing,
      );
      expect(find.text('2 more'), findsOneWidget);
      handle.dispose();
    });

    testWidgets('past 200 rows "Show as list" carries report-tag-list and '
        'names the tag', (tester) async {
      final handle = tester.ensureSemantics();
      final long = tagOf(rows: tagDays(201));
      final log = await pumpTag(tester, long, open: true);
      await tester.tap(byId(SemanticsIds.reportTagMore('ana')));
      await tester.pumpAndSettle();
      final id = SemanticsIds.reportTagList('ana');
      expect(id, 'report-tag-list-ana');
      await tester.scrollUntilVisible(
        byId(id),
        500,
        scrollable: find.byType(Scrollable),
      );
      expect(
        byId(SemanticsIds.reportGroupList(ReportCard.tags.name, 'ana')),
        findsNothing,
      );
      expect(
        tester.getSemantics(byId(id)).getSemanticsData().label,
        'Show tag ana as a list',
      );
      await tester.tap(byId(id));
      await tester.pumpAndSettle();
      expect(log.showAsList, 1);
      handle.dispose();
    });

    testWidgets('the disclosures speak the tag\'s name, never "#", in every '
        'locale', (tester) async {
      final handle = tester.ensureSemantics();
      final long = tagOf(rows: tagDays(201));
      for (final locale in const ['en', 'de', 'ro']) {
        final l10n = lookupAppLocalizations(Locale(locale));
        final name = l10n.reportTagName('ana');
        await pumpTag(
          tester,
          long,
          open: true,
          locale: Locale(locale),
          surface: const Size(360, 1600),
        );
        final more = byId(SemanticsIds.reportTagMore('ana'));
        expect(
          tester.getSemantics(more).label,
          l10n.reportGroupMoreSpoken(197, name),
          reason: locale,
        );
        await tester.tap(more);
        await tester.pumpAndSettle();
        await tester.scrollUntilVisible(
          more,
          500,
          scrollable: find.byType(Scrollable),
        );
        final list = byId(SemanticsIds.reportTagList('ana'));
        final spoken = [
          tester.getSemantics(more).label,
          tester.getSemantics(list).label,
        ];
        expect(spoken, [
          l10n.reportGroupLessSpoken(name),
          l10n.reportGroupListSpoken(name),
        ], reason: locale);
        expect(spoken.join(), isNot(contains('#')), reason: locale);
      }
      handle.dispose();
    });

    testWidgets('the header wears the category its noun is read from: one '
        'uncategorised event beside Trip\'s reads "2 trips" under Trip\'s '
        'avatar', (tester) async {
      final trip = ReportTag(
        key: 'rome',
        label: 'Rome',
        events: 2,
        count: 5,
        minutes: 0,
        lastSeenDay: DateTime.utc(2026, 10, 24),
        // The catalogue's order: Other first.
        categoryIds: const ['other', 'holiday'],
        kind: CategoryKind.trip,
        kindCategoryId: 'holiday',
        rows: tagDays(5),
      );
      await pumpTag(tester, trip);
      final holiday = CalendarCategories.resolve('holiday');
      expect(captionOf(tester).replaceAll(noBreak, ' '), '2 trips · 5 days');
      final avatar = tester.widget<EventAvatar>(find.byType(EventAvatar));
      expect(avatar.icon, CalendarIcons.forKey(holiday.iconKey));
      expect(avatar.color, holiday.color);
      expect(
        tester.widget<FormMeterRow>(headerRow()).meterColor,
        holiday.color,
      );
      expect(
        holiday.color,
        isNot(CalendarCategories.resolve('other').color),
        reason: 'the case tells the two apart',
      );
    });

    /// The header's caption paragraph: drawn whole on its reserved lines,
    /// never in the shrinking one-line slot.
    void expectWholeCaption(WidgetTester tester, String reason) {
      final caption = captionOf(tester);
      expect(
        find.ancestor(of: find.text(caption), matching: find.byType(FittedBox)),
        findsNothing,
        reason: reason,
      );
      final paragraph = tester.renderObject<RenderParagraph>(
        find.descendant(of: headerRow(), matching: find.text(caption)),
      );
      expect(paragraph.didExceedMaxLines, isFalse, reason: reason);
    }

    // §2.2's heights: the caption's lines follow the templates of the shape
    // the tag shows (A1), measured beside the fold glyph with the widest
    // names, never its value. Romanian's cross-month "last …" keeps one line
    // at 1.0; English cross-month takes two at 1.3; Maintenance showing its
    // money reserves no last-seen fallback, one line in Romanian at 2.0.
    for (final (scale, cells) in [
      (
        1.0,
        [
          ('en', ana, false, 360.0, 66.0),
          ('de', ana, false, 360.0, 66.0),
          ('ro', ana, false, 360.0, 66.0),
          ('de', ana, true, 360.0, 66.0),
          ('ro', ana, true, 360.0, 66.0),
          ('ro', ana, true, 412.0, 66.0),
        ],
      ),
      (
        1.3,
        [
          ('en', ana, false, 360.0, 77.4),
          ('de', ana, false, 360.0, 77.4),
          ('en', ana, true, 360.0, 100.8),
          ('de', ana, false, 412.0, 77.4),
        ],
      ),
      (
        2.0,
        [
          ('en', rome, false, 412.0, 104.0),
          ('en', ana, false, 360.0, 140.0),
          ('de', ana, true, 360.0, 140.0),
          ('ro', car, false, 360.0, 104.0),
        ],
      ),
    ]) {
      testWidgets('at $scale the header heights pin §2.2', (tester) async {
        for (final (locale, tag, spansMonths, width, height) in cells) {
          await pumpTag(
            tester,
            tag,
            locale: Locale(locale),
            textScale: scale,
            spansMonths: spansMonths,
            surface: Size(width, 1600),
          );
          expect(
            tester.getSize(headerRow()).height,
            closeTo(height, 1),
            reason: '${tag.key} $locale $width cross-month $spansMonths',
          );
        }
      });

      testWidgets('at $scale no tag caption shrinks or cuts, at 360 and '
          '412, in en, de and ro', (tester) async {
        for (final width in const [360.0, 412.0]) {
          for (final locale in const ['en', 'de', 'ro']) {
            for (final tag in [ana, rome, car]) {
              for (final spansMonths in const [false, true]) {
                final reason =
                    '${tag.key} $locale $width cross-month $spansMonths';
                await pumpTag(
                  tester,
                  tag,
                  open: true,
                  locale: Locale(locale),
                  textScale: scale,
                  spansMonths: spansMonths,
                  surface: Size(width, 1600),
                );
                expectWholeCaption(tester, reason);
                expect(tester.takeException(), isNull, reason: reason);
              }
            }
          }
        }
      });
    }

    // The reviewers' probe: Romanian at 1.0 on 360, a Maintenance tag seen
    // 120 times, cut under bold text while its lines were measured regular.
    final car120 = tagOf(
      label: 'car',
      kind: CategoryKind.maintenance,
      categoryId: 'other',
      count: 120,
      spentCents: 124000,
      rows: tagDays(120),
    );

    testWidgets('under bold text the caption is measured bold: no tag '
        'caption shrinks or cuts, 1.0 to 2.0, at 360 and 412', (tester) async {
      for (final scale in const [1.0, 1.3, 2.0]) {
        for (final width in const [360.0, 412.0]) {
          for (final locale in const ['en', 'de', 'ro']) {
            for (final tag in [ana, rome, car, car120]) {
              for (final spansMonths in const [false, true]) {
                final reason =
                    '${tag.key} ${tag.count} $locale $scale $width '
                    'cross-month $spansMonths';
                await pumpTag(
                  tester,
                  tag,
                  locale: Locale(locale),
                  textScale: scale,
                  spansMonths: spansMonths,
                  surface: Size(width, 1600),
                  boldText: true,
                );
                final paragraph = tester.renderObject<RenderParagraph>(
                  find.descendant(
                    of: headerRow(),
                    matching: find.text(captionOf(tester)),
                  ),
                );
                expect(paragraph.text.style?.fontWeight, FontWeight.bold);
                expectWholeCaption(tester, reason);
              }
            }
          }
        }
      }
    });

    // Seven days of one week, then the 28th of each of the twelve months
    // before today: whichever weekday and month the tag was last seen on,
    // the reserved lines hold it.
    final seenDays = [
      for (var day = 19; day <= 25; day++) DateTime.utc(2026, 10, day),
      for (var month = 0; month < 12; month++)
        DateTime.utc(2025, 11 + month, 28),
    ];
    // Every 4 dp from 320 to 440, 360 and 412 among them: a name compared
    // by length rather than drawn ("Sun" for "Mon") cuts at 340 in German
    // at 1.0 and at 332 in English at 1.3, between the phone widths.
    final sweepWidths = [
      for (var width = 320.0; width <= 440; width += 4) width,
    ];
    for (final scale in const [1.0, 1.3]) {
      testWidgets('at $scale the last-seen caption is never cut, whatever '
          'its weekday and month, from 320 to 440, in en, de and ro', (
        tester,
      ) async {
        for (final width in sweepWidths) {
          for (final locale in const ['en', 'de', 'ro']) {
            for (final spansMonths in const [false, true]) {
              for (final seen in seenDays) {
                final reason =
                    '${seen.toIso8601String().substring(0, 10)} $locale '
                    '$width cross-month $spansMonths';
                await pumpTag(
                  tester,
                  tagOf(lastSeenDay: seen),
                  locale: Locale(locale),
                  textScale: scale,
                  spansMonths: spansMonths,
                  surface: Size(width, 1600),
                );
                expectWholeCaption(tester, reason);
              }
            }
          }
        }
      });
    }

    testWidgets('dark: the tag group wears the dark row surface at the '
        'light geometry', (tester) async {
      await pumpTag(tester, ana, open: true, brightness: Brightness.dark);
      final shell = tester.widget<Material>(
        find
            .descendant(
              of: find.byType(FormRowShell).first,
              matching: find.byType(Material),
            )
            .first,
      );
      expect(shell.color, AppTheme.dark().colorScheme.rowGroup);
      expect(tester.getSize(headerRow()).height, closeTo(66, 1));
      expect(
        tester
            .getSize(
              pickerOf(SemanticsIds.reportTagRow('ana', gym.id, gymDay(1))),
            )
            .height,
        closeTo(62, 1),
      );
      expectWholeCaption(tester, 'dark');
    });

    testWidgets('an open wired tag ends in "Over time": the tag\'s id, '
        '"tag ana over time", its tap; closed or unwired, none', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      final id = SemanticsIds.reportDetailTagOpen('ana');
      await pumpTag(tester, ana, detail: true);
      expect(byId(id), findsNothing, reason: 'closed');

      final log = await pumpTag(tester, ana, open: true, detail: true);
      final data = tester.getSemantics(byId(id)).getSemanticsData();
      expect(data.label, 'tag ana over time');
      expect(data.flagsCollection.isButton, isTrue);
      expect(
        byId(SemanticsIds.reportDetailGroupOpen(ReportCard.tags.name, 'ana')),
        findsNothing,
      );
      final rows = find.byType(FormRowShell);
      expect(
        find.descendant(of: rows.last, matching: byId(id)),
        findsOneWidget,
        reason: 'the last row, after "2 more"',
      );
      await tester.tap(byId(id));
      await tester.pumpAndSettle();
      expect(log.details, 1);

      await pumpTag(tester, ana, open: true);
      expect(byId(id), findsNothing, reason: 'unwired');
      handle.dispose();
    });
  });
}
