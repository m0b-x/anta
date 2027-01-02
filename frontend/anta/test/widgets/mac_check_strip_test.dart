import 'package:flutter/gestures.dart' show PointerDeviceKind;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:material_ui/material_ui.dart';

import 'package:anta/bloc/calendar_checks/calendar_check_detail_bloc.dart';
import 'package:anta/constants/app_theme.dart';
import 'package:anta/constants/calendar_categories.dart';
import 'package:anta/constants/calendar_check_metrics.dart';
import 'package:anta/constants/category_kinds.dart';
import 'package:anta/constants/semantics_ids.dart';
import 'package:anta/constants/shell_metrics.dart';
import 'package:anta/l10n/app_localizations.dart';
import 'package:anta/models/calendar_check_report.dart';
import 'package:anta/widgets/calendar_check_detail_body.dart';
import 'package:anta/widgets/calendar_check_strip.dart';
import 'package:anta/widgets/calendar_check_year_strip.dart';
import 'package:anta/widgets/form_rows.dart';

import '../goldens/support/golden_fonts.dart';
import '../support/mac_layout_variant.dart';
import 'support/check_detail_fixture.dart';
import 'support/layout_errors.dart';

/// The year's strip of a check on the Mac (`docs/macos-overview.md`, V16, V28
/// and V36): each mark a target that reads its period in the card's second
/// line, under the pointer and under the keys, and asks for it.
void main() {
  /// Slots of the fixture's year of weeks: 2 March is the tenth week listed,
  /// Dec 29 the first.
  const firstWeek = 9;
  const runningWeek = 49;
  const tally = '5 missed · 1 not counted';

  final asked = <DateTime>[];

  setUpAll(() async {
    await initializeDateFormatting();
    await loadGoldenFonts();
  });
  setUp(() {
    publishCheckCategories();
    asked.clear();
  });
  tearDown(() => CalendarCategories.updateCache(const []));

  Future<void> show(
    WidgetTester tester, {
    CheckDetailShown? state,
    Locale locale = const Locale('en'),
    double scale = 1,
    Size surface = const Size(400, 900),
    DateTime? openPeriod,
    Brightness brightness = Brightness.light,
    void Function(CheckPeriodResult period, BuildContext mark)? onOpenMark,
    bool onPhone = false,
  }) async {
    if (onPhone) {
      tester.view
        ..devicePixelRatio = 1
        ..physicalSize = surface;
      addTearDown(tester.view.reset);
    } else {
      useMacLayout(tester, surface: surface);
    }
    await tester.pumpWidget(
      MaterialApp(
        theme: brightness == Brightness.light
            ? AppTheme.light()
            : AppTheme.dark(),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        locale: locale,
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(
            context,
          ).copyWith(textScaler: TextScaler.linear(scale)),
          child: child!,
        ),
        home: CheckDetailScreen(
          state: state ?? CheckDetailFixture.shown(),
          openPeriod: openPeriod,
          onOpenMark: onOpenMark,
          onOpenPeriod: (period) => asked.add(period.start),
        ),
      ),
    );
    await tester.pump();
  }

  final row = find.byType(CalendarCheckYearStripRow);
  final strip = find.descendant(
    of: row,
    matching: find.byType(CalendarCheckStrip),
  );

  Rect tileOf(WidgetTester tester, int slot, {int? slots}) {
    final box = tester.getRect(strip);
    return CalendarCheckStripPainter.tileOf(
      slot,
      slots: slots ?? tester.widget<CalendarCheckStrip>(strip).slots,
      size: box.size,
      devicePixelRatio: 1,
    ).shift(box.topLeft);
  }

  /// The card's second line, its bound spaces plain and the lines it keeps
  /// free left out.
  String line(WidgetTester tester) => tester
      .widget<FormMeterRow>(
        find.descendant(of: row, matching: find.byType(FormMeterRow)),
      )
      .caption!
      .replaceAll(RegExp('[\u00a0\u2009]'), ' ')
      .trimRight();

  Future<TestGesture> mouse(WidgetTester tester) async {
    final gesture = await tester.createGesture(kind: PointerDeviceKind.mouse);
    addTearDown(gesture.removePointer);
    await gesture.addPointer(location: Offset.zero);
    return gesture;
  }

  Finder markOf(DateTime start) =>
      find.bySemanticsIdentifier(SemanticsIds.checkDetailMark(start));

  /// Brings the keys to the strip, from the year's ► before it.
  Future<void> tabIn(WidgetTester tester) async {
    for (var i = 0; i < 20; i++) {
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pump();
      if (FocusManager.instance.primaryFocus?.debugLabel == 'Check strip') {
        return;
      }
    }
    fail('Tab never came to the strip');
  }

  Future<void> press(WidgetTester tester, LogicalKeyboardKey key) async {
    await tester.sendKeyEvent(key);
    await tester.pump();
  }

  group('the targets', () {
    for (final scale in [0.85, 1.0, 1.34, 2.0]) {
      testWidgets('are 28 high over the marks at $scale, and the row no '
          'taller for them', (tester) async {
        await show(tester, scale: scale);
        final marks = tester.getRect(strip);
        final target = tester.getRect(
          markOf(CheckDetailFixture.weeks.periods.last.start),
        );
        expect(target.height, CheckMetrics.stripTargetHeight);
        expect(target.center.dy, moreOrLessEquals(marks.center.dy));
        final tile = tileOf(tester, runningWeek);
        expect(target.center.dx, moreOrLessEquals(tile.center.dx));
        expect(
          tester.getSize(row),
          tester.getSize(
            find.descendant(of: row, matching: find.byType(FormMeterRow)),
          ),
        );
      });
    }

    testWidgets('a gap belongs to the nearer of its two marks', (tester) async {
      await show(tester);
      final gesture = await mouse(tester);
      final left = tileOf(tester, 40);
      final right = tileOf(tester, 41);
      expect(right.left - left.right, 2);
      await gesture.moveTo(Offset(left.right + 0.5, left.center.dy));
      await tester.pump();
      expect(line(tester), 'Oct 5 – 11 · 3 of 3 · Kept');
      await gesture.moveTo(Offset(right.left - 0.5, left.center.dy));
      await tester.pump();
      expect(line(tester), 'Oct 12 – 18 · 3 of 3 · Kept');
    });

    testWidgets('end 6 over and under the marks', (tester) async {
      await show(tester);
      final gesture = await mouse(tester);
      final tile = tileOf(tester, 41);
      for (final (y, isRead) in [
        (tile.top - 5.5, true),
        (tile.bottom + 5.5, true),
        (tile.top - 6.5, false),
        (tile.bottom + 6.5, false),
      ]) {
        await gesture.moveTo(Offset(tile.center.dx, y));
        await tester.pump();
        expect(line(tester) != tally, isRead, reason: 'at $y');
      }
    });
  });

  group('the pointer', () {
    testWidgets('reads a week in the words of its row and gives the line back '
        'as it leaves, nothing moving', (tester) async {
      await show(tester);
      final gesture = await mouse(tester);
      final height = tester.getSize(row).height;
      final marks = tester.getRect(strip);
      expect(line(tester), tally);

      await gesture.moveTo(tileOf(tester, runningWeek).center);
      await tester.pump();
      expect(line(tester), 'Dec 7 – 13 · 1 of 3 · Open');
      await gesture.moveTo(tileOf(tester, 32).center);
      await tester.pump();
      expect(line(tester), 'Aug 10 – 16 · 1 of 3 · Not counted');
      expect(tester.getSize(row).height, height);
      expect(tester.getRect(strip), marks);

      await gesture.moveTo(Offset(marks.center.dx, marks.bottom + 200));
      await tester.pump();
      expect(line(tester), tally);
      expect(tester.getSize(row).height, height);
    });

    testWidgets('a click asks for the week, as a click on its row does', (
      tester,
    ) async {
      await show(tester);
      final gesture = await mouse(tester);
      await gesture.moveTo(tileOf(tester, 41).center);
      await tester.pump();
      await gesture.down(tileOf(tester, 41).center);
      await gesture.up();
      await tester.pump();
      expect(asked, [DateTime.utc(2026, 10, 12)]);
    });

    testWidgets('a week to come and one before the check read nothing and '
        'open nothing', (tester) async {
      await show(tester);
      final gesture = await mouse(tester);
      for (final slot in [runningWeek + 1, firstWeek - 1, 0]) {
        await gesture.moveTo(tileOf(tester, slot).center);
        await tester.pump();
        expect(line(tester), tally, reason: 'slot $slot');
        await gesture.down(tileOf(tester, slot).center);
        await gesture.up();
        await tester.pump();
      }
      expect(asked, isEmpty);
    });

    testWidgets('what opens beside a mark is handed the mark\'s own target', (
      tester,
    ) async {
      Rect? beside;
      await show(
        tester,
        onOpenMark: (period, mark) {
          asked.add(period.start);
          final box = mark.findRenderObject()! as RenderBox;
          beside = box.localToGlobal(Offset.zero) & box.size;
        },
      );
      final tile = tileOf(tester, 41);
      final gesture = await mouse(tester);
      await gesture.moveTo(tile.center);
      await tester.pump();
      await gesture.down(tile.center);
      await gesture.up();
      expect(asked, [DateTime.utc(2026, 10, 12)]);
      expect(beside!.center, tile.center);
      expect(beside!.height, CheckMetrics.stripTargetHeight);
    });

    testWidgets('the mark of the open period wears a ring of 2, and only '
        'while it is open', (tester) async {
      final primary = AppTheme.light().colorScheme.primary;
      final ring = find.descendant(
        of: row,
        matching: find.byWidgetPredicate(
          (w) =>
              w is DecoratedBox &&
              w.decoration is BoxDecoration &&
              (w.decoration as BoxDecoration).border ==
                  Border.all(color: primary, width: 2),
        ),
      );
      await show(tester, openPeriod: DateTime.utc(2026, 10, 12));
      expect(tester.getRect(ring), tileOf(tester, 41).inflate(3));
      await show(tester);
      expect(ring, findsNothing);
    });
  });

  group('the keys', () {
    testWidgets('← → Home and End move the mark, Return asks for it, and Esc '
        'leaves', (tester) async {
      await show(tester);
      await tabIn(tester);
      expect(line(tester), 'Dec 7 – 13 · 1 of 3 · Open');
      await press(tester, LogicalKeyboardKey.arrowLeft);
      expect(line(tester), 'Nov 30 – Dec 6 · 3 of 3 · Kept');
      await press(tester, LogicalKeyboardKey.enter);
      expect(asked, [DateTime.utc(2026, 11, 30)]);
      await press(tester, LogicalKeyboardKey.home);
      expect(line(tester), 'Mar 2 – 8 · 3 of 3 · Kept');
      await press(tester, LogicalKeyboardKey.arrowLeft);
      expect(line(tester), 'Mar 2 – 8 · 3 of 3 · Kept');
      await press(tester, LogicalKeyboardKey.arrowRight);
      expect(line(tester), 'Mar 9 – 15 · 3 of 3 · Kept');
      await press(tester, LogicalKeyboardKey.end);
      await press(tester, LogicalKeyboardKey.arrowRight);
      expect(line(tester), 'Dec 7 – 13 · 1 of 3 · Open');
      await press(tester, LogicalKeyboardKey.escape);
      expect(line(tester), tally);
      expect(
        FocusManager.instance.primaryFocus?.debugLabel,
        isNot('Check strip'),
      );
    });

    testWidgets('the strip is one stop of Tab, between the year and the '
        'weeks, and its mark wears the ring', (tester) async {
      await show(tester);
      await tabIn(tester);
      final mark = markOf(DateTime.utc(2026, 12, 7));
      final box = tester.widget<DecoratedBox>(
        find.descendant(of: mark, matching: find.byType(DecoratedBox)).first,
      );
      expect(
        ((box.decoration as BoxDecoration).border! as Border).top.width,
        ShellMetrics.focusRingWidth,
      );
      await press(tester, LogicalKeyboardKey.tab);
      expect(line(tester), tally);
      await press(tester, LogicalKeyboardKey.enter);
      expect(asked, [DateTime.utc(2026, 12, 7)], reason: 'the first week row');
    });

    testWidgets('a key goes on from the mark under the pointer, and the '
        'pointer reads again as it moves', (tester) async {
      await show(tester);
      await tabIn(tester);
      final gesture = await mouse(tester);
      await gesture.moveTo(tileOf(tester, 41).center);
      await tester.pump();
      await press(tester, LogicalKeyboardKey.arrowLeft);
      expect(line(tester), 'Oct 5 – 11 · 3 of 3 · Kept');
      await gesture.moveTo(tileOf(tester, 43).center);
      await tester.pump();
      expect(line(tester), 'Oct 26 – Nov 1 · 3 of 3 · Kept');
    });

    testWidgets('with ⌘ they are the menu bar\'s', (tester) async {
      await show(tester);
      await tabIn(tester);
      await tester.sendKeyDownEvent(LogicalKeyboardKey.metaLeft);
      await press(tester, LogicalKeyboardKey.arrowLeft);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.metaLeft);
      expect(line(tester), 'Dec 7 – 13 · 1 of 3 · Open');
    });
  });

  group('the words', () {
    for (final (locale, week, month) in [
      ('en', 'Nov 30 – Dec 6 · 3 of 3 · Kept', 'November · 20 of 30 kept'),
      (
        'de',
        '30. Nov. – 6. Dez. · 3 von 3 · Eingehalten',
        'November · 20 von 30 eingehalten',
      ),
      (
        'ro',
        '30 nov. – 6 dec. · 3 din 3 · Respectat',
        'noiembrie · 20 din 30 respectate',
      ),
    ]) {
      testWidgets('of a week and of a daily check\'s month in $locale', (
        tester,
      ) async {
        await show(tester, locale: Locale(locale));
        await tabIn(tester);
        await press(tester, LogicalKeyboardKey.arrowLeft);
        expect(line(tester), week);

        await show(
          tester,
          locale: Locale(locale),
          state: CheckDetailFixture.shown(
            of: CheckDetailFixture.check(period: TargetPeriod.day),
            year: CheckDetailFixture.days,
          ),
        );
        await press(tester, LogicalKeyboardKey.end);
        await press(tester, LogicalKeyboardKey.arrowLeft);
        expect(line(tester), month);
      });
    }
  });

  group('a daily check', () {
    CheckDetailShown daily() => CheckDetailFixture.shown(
      of: CheckDetailFixture.check(period: TargetPeriod.day),
      year: CheckDetailFixture.days,
    );

    testWidgets('a click on a month brings its days to the top', (
      tester,
    ) async {
      await show(tester, state: daily());
      await tester.tapAt(
        tileOf(tester, DateTime.september - 1).center,
        kind: PointerDeviceKind.mouse,
      );
      await tester.pumpAndSettle();
      expect(asked, isEmpty);
      final body = tester.getRect(find.byType(CalendarCheckDetailBody));
      final label = tester.getRect(
        find.text(FormSectionLabel.capitals('September')),
      );
      expect(label.top, greaterThanOrEqualTo(body.top));
      expect(label.bottom, lessThan(body.top + 48));
    });

    testWidgets('the month read has the id of its first day', (tester) async {
      await show(tester, state: daily());
      await tabIn(tester);
      await press(tester, LogicalKeyboardKey.home);
      expect(markOf(DateTime.utc(2026, 3)), findsOneWidget);
      expect(
        find.bySemanticsIdentifier(RegExp('check-detail-mark-.*')),
        findsOneWidget,
      );
    });
  });

  group('a screen reader', () {
    SemanticsFinder nodeWith(String identifier) =>
        find.semantics.byPredicate((node) => node.identifier == identifier);

    testWidgets('has one adjustable node with the reading for its value, and '
        'the mark read under it', (tester) async {
      final handle = tester.ensureSemantics();
      await show(tester);
      final node = tester.getSemantics(
        find.bySemanticsIdentifier(SemanticsIds.checkDetailStrip),
      );
      final data = node.getSemanticsData();
      const open = 'from December 7 to December 13: 1 of 3 times, Open';
      expect(data.flagsCollection.isSlider, isTrue);
      expect(data.label, startsWith('2026: 34 weeks kept'));
      expect(data.value, open);
      expect(data.increasedValue, isEmpty);
      expect(
        data.decreasedValue,
        'from November 30 to December 6: 3 of 3 times, Kept',
      );
      expect(node.childrenCount, 1);
      final mark = tester.getSemantics(markOf(DateTime.utc(2026, 12, 7)));
      expect(mark.parent, node);
      expect(mark.label, open);
      expect(mark.flagsCollection.isButton, isTrue);

      tester.semantics.decrease(nodeWith(SemanticsIds.checkDetailStrip));
      await tester.pump();
      expect(line(tester), 'Nov 30 – Dec 6 · 3 of 3 · Kept');
      tester.semantics.tap(
        nodeWith(SemanticsIds.checkDetailMark(DateTime.utc(2026, 11, 30))),
      );
      expect(asked, [DateTime.utc(2026, 11, 30)]);
      handle.dispose();
    });

    for (final brightness in Brightness.values) {
      testWidgets('guidelines while a mark is read, ${brightness.name}', (
        tester,
      ) async {
        final handle = tester.ensureSemantics();
        await show(tester, brightness: brightness);
        await tabIn(tester);
        await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
        await expectLater(tester, meetsGuideline(textContrastGuideline));
        handle.dispose();
      });
    }
  });

  for (final locale in ['en', 'de', 'ro']) {
    testWidgets('at 2.0 in $locale every reading keeps the card\'s height and '
        'its marks in place', (tester) async {
      final errors = await layoutErrorsDuring(() async {
        await show(
          tester,
          locale: Locale(locale),
          scale: 2,
          surface: const Size(400, 1400),
        );
        final card = tester.getSize(row);
        final marks = tester.getRect(strip);
        final label = tester.getTopLeft(
          find.descendant(of: row, matching: find.byType(Text)).first,
        );
        final gesture = await mouse(tester);
        for (var slot = firstWeek; slot <= runningWeek; slot++) {
          await gesture.moveTo(tileOf(tester, slot).center);
          await tester.pump();
          expect(tester.getSize(row), card);
          expect(tester.getRect(strip), marks);
          expect(
            tester.getTopLeft(
              find.descendant(of: row, matching: find.byType(Text)).first,
            ),
            label,
          );
        }
      });
      expect(errors, isEmpty);
    });
  }

  testWidgets('another year read puts the keys on a mark it has', (
    tester,
  ) async {
    await show(tester);
    await tabIn(tester);
    await press(tester, LogicalKeyboardKey.home);
    final few = CheckHistoryYear(
      year: 2026,
      periods: CheckDetailFixture.weeks.periods.sublist(30),
      kept: 9,
      missed: 1,
      excused: 0,
    );
    await show(tester, state: CheckDetailFixture.shown(year: few));
    expect(line(tester), 'Dec 7 – 13 · 1 of 3 · Open');
  });

  testWidgets('the phone\'s strip stays one silent node with no tap', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    await show(tester, onPhone: true);
    final node = tester.getSemantics(
      find.bySemanticsIdentifier(SemanticsIds.checkDetailStrip),
    );
    expect(node.childrenCount, 0);
    expect(node.getSemanticsData().actions, 0);
    expect(node.value, isEmpty);
    await tester.tapAt(tileOf(tester, 41).center);
    await tester.pump();
    expect(line(tester), tally);
    expect(asked, isEmpty);
    handle.dispose();
  });
}
