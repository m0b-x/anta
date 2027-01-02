@Tags(['golden'])
library;

import 'package:flutter/foundation.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:re_editor/re_editor.dart';

import 'package:anta/bloc/markdown_bar/markdown_bar_bloc.dart';
import 'package:anta/constants/app_colors.dart';
import 'package:anta/constants/calendar_categories.dart';
import 'package:anta/constants/shell_metrics.dart';
import 'package:anta/database/database.dart';
import 'package:anta/models/calendar_category.dart';
import 'package:anta/models/calendar_event.dart';
import 'package:anta/models/event_alert.dart';
import 'package:anta/models/recurrence_rule.dart';
import 'package:anta/services/markdown_bar_service.dart';
import 'package:anta/services/settings_service.dart';
import 'package:anta/widgets/event_editor_sheet.dart';
import 'package:anta/widgets/markdown_bar.dart';

import '../database/support/db_test_support.dart';
import '../widgets/support/layout_errors.dart';
import 'support/golden_matrix.dart';

/// The app's own zoom at its largest, in the smallest window and the longest
/// language: three lines of the description take the height of six.
const _zoomed = GoldenCell(
  dark: false,
  locale: Locale('de'),
  textScale: 2.0,
  size: Size(ShellMetrics.windowMinWidth, ShellMetrics.windowMinHeight),
  platform: TargetPlatform.macOS,
);

/// The event form as the Mac has it: a new event, as tall as its rows; a full
/// one while its description has the keys, with the formatting bar in the top
/// line. The description's text is in the test font, as a note's is in its own
/// pictures: the editor names no family.
void main() {
  late AppDatabase db;
  late MarkdownBarBloc bar;

  setUpAll(() {
    // The editor's fork reads the platform once per process.
    debugDefaultTargetPlatformOverride = TargetPlatform.macOS;
    expect(kIsMacOS, isTrue);
    debugDefaultTargetPlatformOverride = null;
  });

  setUp(() async {
    SettingsService.reset();
    db = await openTestDatabase();
    SettingsService.forTesting(db);
    CalendarCategories.updateCache([
      for (final (i, seed) in CalendarCategories.builtInSeeds.indexed)
        CalendarCategory(
          id: seed.id,
          name: seed.id,
          colorValue: seed.colorValue,
          iconKey: seed.iconKey,
          sortOrder: i,
          isBuiltIn: true,
        ),
    ]);
    bar = MarkdownBarBloc(barService: await MarkdownBarService.forTesting(db))
      ..add(const LoadMarkdownBar());
    await bar.stream.firstWhere((state) => state is MarkdownBarLoaded);
  });

  tearDown(() async {
    await bar.close();
    CalendarCategories.updateCache(const []);
    MarkdownBarService.reset();
    SettingsService.reset();
    await db.close();
  });

  const text = '- [x] squats 5x5\n- [x] bench press\n- [ ] **rows**, slow';

  final legDay = CalendarEvent(
    id: 'leg-day',
    title: 'Leg day',
    categoryId: 'gym',
    description: text,
    startDate: DateTime.utc(2026, 8, 20),
    rule: const WeeklyRecurrence(weekdays: {DateTime.thursday}),
    time: const EventTime(startMinute: 18 * 60, durationMinutes: 90),
    tracksPresence: true,
    countOccurrences: true,
  );

  /// Opens what [show] opens from a page of [cell], with what was reported
  /// meanwhile.
  Future<List<FlutterErrorDetails>> open(
    WidgetTester tester,
    GoldenCell cell,
    Future<Object?> Function(BuildContext context) show, {
    bool typing = false,
  }) async {
    setGoldenSurface(tester, cell);
    return layoutErrorsDuring(() async {
      await tester.pumpWidget(
        BlocProvider<MarkdownBarBloc>.value(
          value: bar,
          child: goldenApp(
            cell,
            home: Builder(
              builder: (context) => Scaffold(
                backgroundColor: Theme.of(context).colorScheme.pageGround,
                body: Center(
                  child: TextButton(
                    onPressed: () => show(context),
                    child: const Text('open'),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
      if (!typing) return;
      tester
          .widget<CodeEditor>(find.byType(CodeEditor))
          .focusNode!
          .requestFocus();
      await tester.pumpAndSettle();
    });
  }

  for (final cell in macGoldenCells) {
    testWidgets('a new event on the Mac, ${cell.label}', (tester) async {
      final errors = await open(
        tester,
        cell,
        (context) => EventEditorSheet.show(
          context,
          defaultDate: DateTime.utc(2026, 8, 20),
        ),
      );
      expect(errors, isEmpty);
      await expectGolden('event_editor_mac_new', cell);
    });
  }

  for (final cell in [...macGoldenCells, _zoomed]) {
    testWidgets('a full event on the Mac, its description typed in, '
        '${cell.label}', (tester) async {
      final errors = await open(
        tester,
        cell,
        (context) => EventEditorSheet.show(
          context,
          defaultDate: DateTime.utc(2026, 8, 20),
          initialEvent: legDay,
          initialAlerts: const [
            EventAlert(id: 'alert', eventId: 'leg-day', offsetMinutes: 30),
          ],
        ),
        typing: true,
      );
      expect(errors, isEmpty);
      expect(find.byType(MarkdownBar), findsOneWidget);
      await expectGolden('event_editor_mac_full', cell);
    });
  }
}
