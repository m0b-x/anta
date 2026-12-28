import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import 'package:anta/constants/app_theme.dart';
import 'package:anta/constants/semantics_ids.dart';
import 'package:anta/constants/shell_metrics.dart';
import 'package:anta/l10n/app_localizations.dart';
import 'package:anta/models/calendar_event.dart';
import 'package:anta/models/recurrence_rule.dart';
import 'package:anta/services/text_zoom.dart';
import 'package:anta/widgets/event_detail_sheet.dart';
import 'package:anta/widgets/event_read_rows.dart';
import 'package:anta/widgets/focus_ring.dart';
import 'package:anta/widgets/form_rows.dart';

import '../goldens/support/golden_fonts.dart';
import '../support/mac_layout_variant.dart';

/// What an event's details say in the Mac's popover of 320, and beside it what
/// the phone's sheet does (`docs/macos-calendar-spec.md` §8).
///
/// Drawn with real glyphs: the test font's are near twice as wide, and would
/// break lines that no Mac breaks.
void main() {
  setUpAll(() async {
    await loadGoldenFonts();
    await loadMacFontStandIn();
  });

  final now = DateTime.now();
  final today = DateTime.utc(now.year, now.month, now.day);
  DateTime offset(int days) => today.add(Duration(days: days));

  CalendarEvent event({
    RecurrenceRule rule = const OneTimeRecurrence(),
    DateTime? startDate,
    String? description,
    bool tracksPresence = false,
  }) => CalendarEvent(
    id: 'e1',
    title: 'Physiotherapy',
    categoryId: 'health',
    startDate: startDate ?? today,
    rule: rule,
    description: description,
    tracksPresence: tracksPresence,
  );

  final series = event(
    rule: const WeeklyRecurrence(weekdays: {1, 3, 5}, interval: 2),
    startDate: offset(-70),
    tracksPresence: true,
  );
  final dates = event(
    startDate: offset(-7),
    rule: SpecificDatesRecurrence(
      dates: {for (var i = -1; i < 11; i++) offset(7 * i)},
    ),
  );

  Future<void> open(
    WidgetTester tester,
    CalendarEvent event, {
    bool isMac = true,
    Locale locale = const Locale('en'),
    double zoom = 1,
    bool isDark = false,
  }) async {
    if (isMac) {
      useMacLayout(tester);
    } else {
      addTearDown(tester.view.reset);
      tester.view
        ..physicalSize = const Size(412, 915)
        ..devicePixelRatio = 1;
    }
    // Drops what an earlier call of the same case left open.
    await tester.pumpWidget(const SizedBox());
    await tester.pumpWidget(
      MaterialApp(
        theme: isDark ? AppTheme.dark() : AppTheme.light(),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        locale: locale,
        builder: (context, child) => MediaQuery.withClampedTextScaling(
          minScaleFactor: zoom,
          maxScaleFactor: zoom,
          child: child!,
        ),
        home: Scaffold(
          body: FormSheetAnchor(
            builder: (anchor, _) => TextButton(
              onPressed: () => EventDetailSheet.show(
                anchor,
                anchor: anchor,
                event: event,
                day: today,
                onPresenceChanged: (_, _) {},
              ),
              child: const Text('open'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(
      find.text('open'),
      kind: isMac ? PointerDeviceKind.mouse : PointerDeviceKind.touch,
    );
    await tester.pumpAndSettle();
    expect(
      find.bySemanticsIdentifier(SemanticsIds.popover),
      isMac ? findsOneWidget : findsNothing,
    );
  }

  for (final locale in AppLocalizations.supportedLocales) {
    testWidgets('in ${locale.languageCode} no line of a row is cut short at '
        'any zoom', (tester) async {
      final row = find.descendant(
        of: find.byType(FormRowGroup),
        matching: find.byType(RichText),
      );
      for (final zoom in TextZoom.steps) {
        for (final event in [dates, series]) {
          await open(tester, event, locale: locale, zoom: zoom);
          expect(row, findsWidgets);
          final cut = [
            for (final element in row.evaluate())
              if ((element.renderObject! as RenderParagraph).didExceedMaxLines)
                (element.widget as RichText).text.toPlainText(),
          ];
          expect(cut, isEmpty, reason: 'at $zoom');
        }
      }
    });
  }

  for (final isMac in [true, false]) {
    final where = isMac ? '' : 'on the phone ';

    testWidgets('${where}a date of the next ones '
        '${isMac ? 'is never broken' : 'is written as it is anywhere'}', (
      tester,
    ) async {
      await open(tester, series, isMac: isMac);
      final then = tester.widget<Text>(find.textContaining('then ')).data!;
      final format = DateFormat.MMMEd('en');
      final written = then.substring('then '.length).split(' · ');
      expect(written, hasLength(greaterThan(1)));
      final ahead = [for (var i = 1; i < 40; i++) format.format(offset(i))];
      for (final date in written) {
        expect(date.contains('\u00a0'), isMac);
        expect(date.contains(' '), !isMac);
        expect(ahead, contains(date.replaceAll('\u00a0', ' ')));
      }
    });

    testWidgets('${where}the pencil of the description is '
        '${isMac ? 'on its first line and as far in' : 'in the corner'}', (
      tester,
    ) async {
      for (final description in [null, 'Squats\n\nand the bike']) {
        await open(tester, event(description: description), isMac: isMac);
        final cell = tester.getRect(find.byType(EventDescriptionCell));
        final pencil = tester.getRect(
          find.descendant(
            of: find.byType(EventDescriptionCell),
            matching: find.byType(FormTrailingButton),
          ),
        );
        final inset = isMac ? 6 : 0;
        expect(pencil.top - cell.top, inset);
        expect(cell.right - pencil.right, inset);
      }
    });
  }

  testWidgets('on the phone what it says of when, and the way to a '
      'description, keep to the lines they had', (tester) async {
    await open(tester, dates, isMac: false);
    int? linesOf(Finder text) => tester.widget<Text>(text).maxLines;
    expect(linesOf(find.textContaining('11 of 12 ahead')), 2);
    expect(linesOf(find.text('Add description')), 1);
  });

  testWidgets('the way to a description shows the keys', (tester) async {
    await open(tester, event());
    final way = find.text('Add description');
    Focus.of(tester.element(way)).requestFocus();
    await tester.pumpAndSettle();
    final ring = find.ancestor(of: way, matching: find.byType(FocusRing));
    final line = tester.widget<DecoratedBox>(
      find.descendant(of: ring, matching: find.byType(DecoratedBox)).first,
    );
    expect(
      ((line.decoration as BoxDecoration).border! as Border).top.width,
      ShellMetrics.focusRingWidth,
    );
  });

  for (final isDark in [false, true]) {
    testWidgets('all of it can be read and every button has a name'
        '${isDark ? ', in dark' : ''}', (tester) async {
      final semantics = tester.ensureSemantics();
      for (final event in [
        dates,
        series,
        event(description: 'Squats, then the *bike*'),
      ]) {
        await open(tester, event, isDark: isDark);
        await expectLater(tester, meetsGuideline(textContrastGuideline));
        await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
      }
      semantics.dispose();
    });
  }
}
